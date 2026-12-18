import Foundation

/// What a gesture over the recording's wave sounds apart from the playing (kit rules, «Запись: отрезок, курсор,
/// скорость», 18.12; canvas R-03, R-04): the cursor dragged sounds the stretch under it (scrub), an edge dragged plays the
/// second at it round. Only the rules, in whole milliseconds; `RecordingPlayer` sounds them.
enum RecordingScrub {
    /// How much of the recording a dragged cursor sounds from where it is, in milliseconds. No source gives it: about
    /// as long as a finger takes to cross it slowly, and short enough to stop soon after the finger (E-reccursor-15).
    static let grain = 250
    /// The stretch at an edge that goes round while the edge is dragged: a second, in milliseconds.
    static let second = 1000

    /// The stretch a cursor dragged to `moment` sounds: the one sounding while it still holds the cursor (a finger that
    /// goes on slowly with the sound), else a new one from the cursor; empty at the recording's end.
    static func grain(at moment: Int, sounding: Range<Int>?, length: Int) -> Range<Int> {
        if let sounding, sounding.contains(moment) { return sounding }
        let from = min(max(0, moment), max(0, length))
        return from..<min(max(0, length), from + grain)
    }

    /// The second at an edge of a whole segment that goes round while the edge is dragged (R-03: «секунда до конца /
    /// от начала»): from the start, or up to the end, never past the other edge.
    static func edgeSecond(at edge: RecordingSegment.Edge, of segment: Range<Int>) -> Range<Int> {
        switch edge {
        case .start: segment.lowerBound..<min(segment.upperBound, segment.lowerBound + second)
        case .end: max(segment.lowerBound, segment.upperBound - second)..<segment.upperBound
        }
    }

    /// Whether a stretch going round may stay for the one asked: both ends within a step (a tenth of a second), so the
    /// file is not read again for every point the finger moves (E-reccursor-8).
    static func near(_ sounding: Range<Int>?, _ asked: Range<Int>) -> Bool {
        guard let sounding else { return false }
        return abs(sounding.lowerBound - asked.lowerBound) < RecordingSegment.step
            && abs(sounding.upperBound - asked.upperBound) < RecordingSegment.step
    }
}
