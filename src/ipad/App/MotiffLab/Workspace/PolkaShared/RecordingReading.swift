import Foundation

/// A recording, or a stretch of it, with the scan server (brief 4.12): one at a time in the app, for as long as its piece is open, whichever
/// screen of the piece or the library is on. Nothing waits in a queue: without a network it ends at once and says so. What is made of the
/// notes heard is the caller's, and the recording counts as being read until that is done.
@MainActor
final class RecordingReading: ObservableObject {
    struct Asked: Equatable, Sendable {
        let project: String
        let original: String
        /// In milliseconds of the recording; nil for the whole of it.
        var stretch: Range<Int>?
    }

    typealias Heard = Result<HeardRecording, RecordingProblem>
    typealias Hearing = @MainActor (URL, Range<Int>?, Account, UIText, @escaping (RecordingHearing.Step) -> Void) async -> Heard

    static let shared = RecordingReading()

    @Published private(set) var asked: Asked?
    @Published private(set) var step = RecordingHearing.Step.decoding
    /// Everything was heard, and the notes are being kept: nothing is left to stop.
    @Published private(set) var keeping = false
    private var running: Task<Heard, Never>?
    private let hearing: Hearing
    private let sounds: URL?

    /// `hearing` and the folder of the sounds: the tests give their own.
    init(sounds: URL? = nil, hearing: Hearing? = nil) {
        self.sounds = sounds
        self.hearing = hearing ?? { url, stretch, account, text, progress in
            await RecordingHearing.hear(url, stretch: stretch, account: account, text: text, progress: progress)
        }
    }

    /// Sends the sound asked for and gives `keep` what was heard in it, or why nothing was; nothing once it was stopped. Changes `asked`,
    /// `step` and `keeping`.
    func read(_ asked: Asked, account: Account, text: UIText, keep: (Heard) async -> Void) async {
        guard self.asked == nil else { return await keep(.failure(RecordingProblem(text["polkaRecording.read.other"]))) }
        guard let url = OriginalSounds.file(project: asked.project, original: asked.original, in: sounds ?? OriginalSounds.root) else {
            return await keep(.failure(RecordingProblem(text["polkaRecording.missing.short"])))
        }
        self.asked = asked
        step = .decoding
        let task = Task { [weak self, hearing] in
            await hearing(url, asked.stretch, account, text) { step in if !Task.isCancelled { self?.step = step } }
        }
        running = task
        let heard = await task.value
        guard running == task else { return }
        running = nil
        keeping = true
        await keep(heard)
        (self.asked, keeping) = (nil, false)
    }

    /// What was sent is let go, and nothing comes of it; false where nothing was left to stop.
    @discardableResult
    func stop() -> Bool {
        guard let running else { return false }
        running.cancel()
        (self.running, asked) = (nil, nil)
        return true
    }

    /// How far the reading of this recording is, in parts; nil where it is not read now.
    func progress(project: String?, original: String) -> (done: Int, count: Int)? {
        guard let asked, asked.project == project, asked.original == original else { return nil }
        if case .hearing(let done, let count, _) = step { return (done, count) }
        return (0, 1)
    }
}
