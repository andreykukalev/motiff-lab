import Foundation

/// How far the recording lies from the piano's ordinary tuning (`RecordingTuning`), measured once «Звук записи» asks and kept
/// while the recording is open. Nothing is said of a recording too near to matter, or whose tones do not agree.
@MainActor
final class PolkaRecordingTuning: ObservableObject {
    /// Cents over (above 0) or under the piano's keys; nil until measured, and when it cannot be told.
    @Published private(set) var measured: Int?
    private var sound: (url: URL, milliseconds: Int)?
    private var measuring: Task<Void, Never>?

    /// The recording's sound has opened.
    func take(_ url: URL, milliseconds: Int) {
        sound = (url, milliseconds)
    }

    /// Measures the recording in the background, the first time.
    func measure() {
        guard measuring == nil, let sound else { return }
        measuring = Task { [weak self] in
            let reading = Task.detached(priority: .utility) { RecordingTuning.cents(of: sound.url, milliseconds: sound.milliseconds) }
            let cents = await withTaskCancellationHandler { await reading.value } onCancel: { reading.cancel() }
            if !Task.isCancelled { self?.measured = cents }
        }
    }

    /// The screen goes.
    func rest() {
        measuring?.cancel()
    }

    /// How far the recording sounds from the piano's keys now, with its pitch moved by `cents`, and what «Подстроить» sets;
    /// nil while there is nothing to do.
    nonisolated static func off(_ measured: Int?, moved cents: Int) -> (cents: Int, set: Int)? {
        guard let measured, abs(measured) > RecordingTuning.fine, abs(measured + cents) > RecordingTuning.fine else { return nil }
        return (measured + cents, -measured)
    }
}
