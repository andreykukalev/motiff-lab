import Combine
import Foundation

/// The notes of one recording, heard on this iPad in the background and kept (1.34, #1453): the one thing screens ask for
/// them. What they get is approximate, a machine's hearing and never the truth, and is shown as such. The recording is
/// heard window by window, what the musician looks at first; a screen says where that is (`look`) and lets go when it
/// leaves (`rest`), or the hearing goes on without it. Several may ask at once, each for itself (`Asker`): it is heard until
/// all have let go.
@MainActor
final class RecordingNotes: ObservableObject {
    /// Who asks, the one heard for first before the others.
    enum Asker: CaseIterable, Sendable {
        /// The hints to the segment, which wait for all of it.
        case hints
        /// The keyboard, round the place heard.
        case keys
        /// The dots under the wave, of all the recording, from what shows on.
        case sounds
    }

    enum State: Equatable, Sendable {
        /// Nothing is being heard: not asked for yet, or let go.
        case resting
        case hearing
        /// The whole recording was heard.
        case heard
        /// This iPad needs longer than `patience` for a window, so it heard no further.
        case tooSlow
        /// The sound could not be read or the engine did not work.
        case failed
        /// This build has no engine.
        case off
    }

    /// How fast this iPad hears, in seconds.
    struct Pace: Equatable, Sendable {
        /// What the engine took to be ready, this time; nil when it was not needed.
        var ready: Double?
        /// The first window heard this time, when the engine may still be warming up, and the fastest window ever.
        var first: Double?
        var fastest: Double?
    }

    /// The longest a window may take, in seconds, for the notes to come while the musician works (#1453).
    nonisolated static let patience = 5.0
    /// The windows heard before the pace is judged: the first ones are slow on any iPad.
    static let trial = 2

    @Published private(set) var state: State
    /// The windows heard so far.
    @Published private(set) var windows: [Int: RecordingNotesStore.Window] = [:]
    private(set) var pace = Pace()

    private let sound: URL
    private let plan: HearingWindows
    private let source: (any RecordingNotesSource)?
    private let store: RecordingNotesStore
    private let patience: Double
    private var inView: [Asker: Range<Int>] = [:]
    private var hearing: Task<Void, Never>?

    /// The recording at `sound`, `milliseconds` long.
    init(
        _ sound: URL, milliseconds: Int, source: (any RecordingNotesSource)? = RecordingNotesSources.current(),
        kept folder: URL = RecordingNotesStore.folder, patience: Double = RecordingNotes.patience
    ) {
        self.sound = sound
        self.source = source
        self.patience = patience
        plan = HearingWindows(milliseconds: milliseconds)
        store = RecordingNotesStore(sound: sound, engine: source?.engine ?? "", folder: folder)
        state = source == nil ? .off : .resting
    }

    /// The notes that sound in the stretch, in milliseconds of the recording, in time order: also those struck before it;
    /// nil until all of it was heard. The windows beside the stretch may still add to it: a note that sounds on past what
    /// was heard ends there, and one struck more than `HearingWindows.lead` before it is not known.
    func notes(in stretch: Range<Int>) -> [HeardNote]? {
        let under = plan.windows(under: stretch)
        guard under.allSatisfy({ windows[$0] != nil }) else { return nil }
        // Two windows before, for a long note held into the stretch, and one after, for one held out of it.
        let near = (under.lowerBound - 2)..<(under.upperBound + 1)
        return HearingWindows.joined(windows.filter { near.contains($0.key) }.mapValues(\.spans))
            .filter { $0.start < max(stretch.lowerBound + 1, stretch.upperBound) && $0.end > stretch.lowerBound }
    }

    /// The musician looks at the stretch: hearing begins, if it has not, and goes to it next.
    func look(at stretch: Range<Int>, for asker: Asker = .keys) {
        inView[asker] = stretch
        guard state == .resting, let source else { return }
        state = .hearing
        hearing = Task(priority: .utility) { [hearing] in
            await hearing?.value
            guard !Task.isCancelled else { return }
            let end = await hear(with: source)
            await source.rest()
            if !Task.isCancelled { state = end }
        }
    }

    /// Lets go: with nobody else asking, hearing stops after the window it is in, and the next `look` goes on from there, also after a failure:
    /// one who lets go and asks again has it tried again while others still ask.
    func rest(_ asker: Asker = .keys) {
        guard inView.removeValue(forKey: asker) != nil else { return }
        guard inView.isEmpty else {
            if state == .failed || state == .tooSlow { state = .resting }
            return
        }
        hearing?.cancel()
        if state != .off, state != .heard { state = .resting }
    }

    /// Hears the windows not heard yet, one after another; answers why it stopped.
    private func hear(with source: any RecordingNotesSource) async -> State {
        if windows.isEmpty {
            windows = await Task.detached(priority: .utility) { [store] in store.windows() }.value
            pace.fastest = windows.values.map(\.seconds).min()
        }
        guard next != nil else { return .heard }
        guard let ready = await twice({ try await ContinuousClock().measure { try await source.prepare() } }) else { return .failed }
        pace.ready = ready / .seconds(1)
        while let next {
            await coolDown()
            guard let window = await twice({ try await hear(next, with: source) }) else { return .failed }
            windows[next] = window
            pace.first = pace.first ?? window.seconds
            pace.fastest = min(pace.fastest ?? .infinity, window.seconds)
            if windows.count >= Self.trial, let fastest = pace.fastest, fastest > patience { return .tooSlow }
        }
        return .heard
    }

    /// The window to hear next: of the first asker whose stretch was not all heard, else on from the last one's.
    private var next: Int? {
        let heard = Set(windows.keys)
        let asked = Asker.allCases.compactMap { inView[$0] }
        let waits = asked.first { !plan.windows(under: $0).allSatisfy(heard.contains) }
        return plan.next(after: heard, lookingAt: waits ?? asked.last ?? 0..<0)
    }

    /// One window heard and kept.
    private func hear(_ window: Int, with source: any RecordingNotesSource) async throws -> RecordingNotesStore.Window {
        let clock = ContinuousClock()
        let start = clock.now
        let spans = try await source.hear(HearingWindows.sound(of: window), of: sound)
        let heard = RecordingNotesStore.Window(spans: spans, seconds: start.duration(to: clock.now) / .seconds(1))
        await Task.detached(priority: .utility) { [store] in store.keep(heard, at: window) }.value
        return heard
    }

    /// The work's answer, tried once more when it fails, as the system may take the engine away for a moment; nil when it
    /// failed twice or hearing was let go.
    private func twice<Answer>(_ work: () async throws -> Answer) async -> Answer? {
        for _ in 0..<2 where !Task.isCancelled {
            if let answer = try? await work() { return answer }
        }
        return nil
    }

    /// Waits while the iPad is hot: the notes can wait, the musician's playing cannot.
    private func coolDown() async {
        while ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue, !Task.isCancelled {
            try? await Task.sleep(for: .seconds(10))
        }
    }
}
