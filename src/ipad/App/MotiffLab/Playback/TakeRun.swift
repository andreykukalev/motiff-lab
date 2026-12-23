import AVFoundation
import Foundation
import QuartzCore

/// One take from the tap on its button to its end (brief 4.4.16, 4.9.6): with «Отсчёт» on the count goes first, in the
/// metronome's own clicks while it runs (its bars then go on from where the music starts), else in the take's; the
/// microphone begins `TakeRun.early` before the first note, so its start is not cut, and never holds the count. Another
/// place, tempo or metronome while it counts counts again. Not here: the place, the store, the views (PolkaTakes).
@MainActor
final class TakeRun: ObservableObject {
    enum Stage: Equatable {
        case none, preparing, counting
        case recording(since: Date)
    }

    /// The seconds before the first note a take keeps (brief 4.4.16: «последние полсекунды перед ней»).
    static let early = 0.5
    /// The notes' player tells within this many seconds that it stopped; the metronome clicks by itself only then.
    private static let settled = 0.05
    /// The microphone gets its moment this many seconds before it, when the count surely sounds.
    private static let ahead = 0.3
    /// How often the count is looked at, in seconds: as the player's reports come.
    private static let look = 0.033
    /// A count that stands still this many seconds in all is let go: its engine stopped and did not start again.
    private static let stall = 1.0

    @Published private(set) var stage = Stage.none
    /// The count as it is heard, for the beats at the top.
    let beats = CountInBeats()
    /// The count the take begins with, at the metronome's beats a minute where it clicks; nil without one. The owner's.
    var count: @MainActor (_ beatsPerMinute: Int?) -> CountInReport? = { _ in nil }
    /// What the metronome clicked as the take began.
    private(set) var click: TakeClick?

    private let recorder: any TakeMicrophone
    private let clicks = TakeClicks()
    /// The count under way, as it began, and whether the metronome's clock counts it.
    private var begun: (report: CountInReport, byMetronome: Bool)?
    private var begunAt = 0.0
    /// Whether the microphone has its moment.
    private var due = false
    /// Lets the count go when the system stops the sound, whichever clock counts and whoever hears the system first.
    private var keeper: EngineKeeper?
    private var following: Task<Void, Never>?

    init(recorder: (any TakeMicrophone)? = nil) {
        self.recorder = recorder ?? TakeRecorder()
    }

    var since: Date? {
        if case .recording(let since) = stage { since } else { nil }
    }

    /// Asks for the microphone the first time, then counts, or records at once without a count. Nil once it does.
    func start() async -> TakeRecorder.Problem? {
        guard stage == .none else { return nil }
        stage = .preparing
        if let refused = await recorder.prepare() {
            stage = .none
            return refused
        }
        if count(nil) != nil { try? await Task.sleep(for: .seconds(Self.settled)) }
        guard stage == .preparing else {
            // Cancelled while the iPad asked: the microphone goes with it, unless another take was begun since.
            if stage == .none { recorder.cancel() }
            return nil
        }
        if let first = wanted() {
            begin(first)
            return nil
        }
        guard recorder.record(after: 0) else {
            cancel()
            return .failed
        }
        click = Metronome.shared.clicking.map { TakeClick($0) }
        stage = .recording(since: Date())
        return nil
    }

    /// The take ends and is kept by the caller; nil where nothing was recorded.
    func finish() -> TakeRecorder.Recorded? {
        guard since != nil else { return nil }
        stage = .none
        return recorder.stop()
    }

    /// A take not yet begun goes, its count too: nothing is recorded or played.
    func cancel() {
        guard stage == .preparing || stage == .counting else { return }
        endCount()
        recorder.cancel()
        stage = .none
    }

    // MARK: - The count

    private func wanted() -> (report: CountInReport, byMetronome: Bool)? {
        let clicking = Metronome.shared.clicking
        return count(clicking?.bpm).map { ($0, clicking != nil) }
    }

    private func begin(_ next: (report: CountInReport, byMetronome: Bool)) {
        begun = next
        due = false
        stage = .counting
        if next.byMetronome {
            clicks.stop()
            Metronome.shared.clock.start(next.report, then: next.report.count.into / next.report.ticksPerSecond)
        } else {
            clicks.start(next.report)
        }
        begunAt = CACurrentMediaTime()
        if keeper == nil { keeper = EngineKeeper(nil) { [weak self] in self?.soundTaken() } }
        guard following == nil else { return }
        following = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.look))
                guard !Task.isCancelled else { return }
                self?.follow()
            }
        }
    }

    /// A call, the app in the background, the headphones gone: nothing goes on from the speaker or is recorded. The
    /// metronome stops by its own keeper too, but may hear the system after this one, and would click on until then.
    private func soundTaken() {
        Metronome.shared.stop()
        cancel()
    }

    /// Whether a count begun as `first` and now at `report`, `seconds` later, has stood still too long.
    static func stands(_ first: CountInReport, at report: CountInReport, after seconds: Double) -> Bool {
        seconds - (first.seconds - report.seconds) > stall
    }

    /// Looks at the count: another one wanted begins it again, near its end the microphone gets its moment, and at its end
    /// the take is on.
    private func follow() {
        guard stage == .counting, let begun else { return }
        if let next = wanted(), next != begun { return again(next) }
        switch (begun.byMetronome ? Metronome.shared.clock : clicks.clock).counting {
        case .under(let report):
            if Self.stands(begun.report, at: report, after: CACurrentMediaTime() - begunAt) { return cancel() }
            beats.show(report, after: -AVAudioSession.sharedInstance().outputLatency)
            if !due, report.left < report.count.length, report.seconds < Self.early + Self.ahead { schedule(report) }
        case .over:
            guard due else { return cancel() } // The iPad stood still through the microphone's moment: no take without it.
            endCount(metronomeGoesOn: true)
            stage = .recording(since: Date())
        case .none:
            // Its sound could not start.
            cancel()
        }
    }

    private func again(_ next: (report: CountInReport, byMetronome: Bool)) {
        if begun?.byMetronome == true, !next.byMetronome { Metronome.shared.clock.stop() }
        guard !due || recorder.again() else { return cancel() }
        begin(next)
    }

    /// The microphone begins `early` before the first note, or at once when that is nearer.
    private func schedule(_ report: CountInReport) {
        let early = min(Self.early, report.seconds)
        due = recorder.record(after: report.seconds - early)
        guard due else { return cancel() }
        click = begun?.byMetronome == true ? Metronome.shared.clicking.map { TakeClick($0, after: report, early: early) } : nil
    }

    /// The count's clicks stop; the metronome's go on by themselves from a bar's start, or after the count from where it
    /// brought them (`metronomeGoesOn`).
    private func endCount(metronomeGoesOn: Bool = false) {
        following?.cancel()
        following = nil
        keeper = nil
        clicks.stop()
        if !metronomeGoesOn, begun?.byMetronome == true { Metronome.shared.restartBars() }
        begun = nil
        beats.show(nil)
    }
}
