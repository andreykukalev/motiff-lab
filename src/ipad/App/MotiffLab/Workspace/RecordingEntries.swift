import Foundation

/// The saved segments and marks of a recording as its screen uses them (2.0 stage 2; brief 4.13.10; canvas B-148;
/// decision record 0042): one list in the order of the recording, an entry with an end a segment, one without a mark
/// at a point. Only the rules that read music-core's answer, with no sound and no words: which entry the segment in
/// the loop is, which entry a call has just made, how music-core will hold a stretch. The list, its order and
/// every limit are music-core's (`RecordingWorkAnswer`); the segment's own rules are `RecordingSegment`'s.
extension RecordingWorkAnswer.Segment {
    /// The entry as the player holds a segment; nil for a mark.
    var segment: RecordingSegment? {
        endMs.map { RecordingSegment(start: startMs, end: $0) }
    }
}

extension RecordingWorkAnswer {
    /// The saved segments, and the marks, counted apart for the panel's row («4 отрезка», B-148).
    var segmentCount: Int { segments.count - markCount }
    var markCount: Int { segments.filter(\.isMark).count }

    /// The saved segment that the segment in the loop is, in a recording `length` long: the first whose ends are the
    /// loop's once held within the sound this iPad has (a segment saved where the recording was known longer plays up
    /// to the sound's end, 0042 decision 5). Nil with no whole segment in the loop, and for one not saved.
    func saved(as held: RecordingSegment?, length: Int) -> Segment? {
        guard let held, held.end != nil else { return nil }
        return segments.first { $0.segment?.within(length) == held }
    }

    /// The entry this answer has and the list `before` had not: the one the call made.
    func made(since before: [Segment]) -> Segment? {
        let known = Set(before.map(\.id))
        return segments.first { !known.contains($0.id) }
    }

    /// A segment, or with no end a mark, as music-core will hold it (0042, decision 5: within the length it knows,
    /// which may be a millisecond off the one the player reads from the sound's file; as it is while it knows none):
    /// a segment by its own rule (`RecordingSegment.within`), a mark at its point, which may be the recording's very
    /// end, and no later.
    func held(_ stretch: RecordingSegment) -> RecordingSegment {
        guard let durationMs else { return stretch }
        guard stretch.end != nil else { return RecordingSegment(start: min(max(0, stretch.start), durationMs), end: nil) }
        return stretch.within(durationMs)
    }
}
