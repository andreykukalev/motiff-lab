import Foundation

/// «Отсюда» and «Досюда» pressed on the recording's shelf (2.0 stage 2; canvas B-145): a press sets an edge of the
/// segment where the sound is at that instant, also while it plays, so a second press that follows at once (a finger
/// that bounced on the glass) would move the edge it has just set, or close the segment it has just opened as one too
/// short to hear. A press counts unless it follows the last one that counted within `gap`.
struct RecordingMarkPresses {
    /// The shortest time between two presses that both count, in seconds. No source gives the number (a question for
    /// Andrei in the lane's note): a third of a second is longer than a bounce and shorter than any phrase marked on
    /// purpose.
    static let gap = 0.3

    private var last: Double?

    /// Whether a press at `time` counts, in seconds of any clock that only goes forward; one that counts is the last.
    mutating func counts(at time: Double) -> Bool {
        if let last, time - last < Self.gap { return false }
        last = time
        return true
    }
}
