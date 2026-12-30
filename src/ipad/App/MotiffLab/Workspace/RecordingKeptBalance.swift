import Combine
import Foundation

/// How the musician made one recording easier to hear, «EQ» and «Бас на октаву выше», kept on this iPad
/// (`ViewStates.recordingBalance`): put back as the recording opens and written with each change. The one reader and writer
/// of it.
@MainActor
final class RecordingKeptBalance {
    private var following: AnyCancellable?

    init(project: String?, original: String?, shaping: RecordingShaping, defaults: UserDefaults) {
        guard let project, let original else { return }
        if let kept = ViewStates.recordingBalance(project, original, in: defaults) {
            shaping.tone = RecordingTone(kept.tone)
            shaping.bassUp = kept.bassUp
        }
        following = shaping.$tone.combineLatest(shaping.$bassUp).map { RecordingBalance(tone: $0.value, bassUp: $1) }
            .removeDuplicates().dropFirst()
            .sink { ViewStates.keepRecordingBalance($0, project, original, in: defaults) }
    }
}
