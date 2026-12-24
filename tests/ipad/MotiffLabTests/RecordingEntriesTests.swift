import XCTest
@testable import MotiffLab

/// The rules that read a recording's saved segments and marks from music-core's answer (2.0 stage 2; canvas B-148;
/// decision record 0042): which entry the segment in the loop is, which entry a call made, how many of each there
/// are, and how a stretch is held to the length music-core knows.
final class RecordingEntriesTests: XCTestCase {
    private typealias Entry = RecordingWorkAnswer.Segment

    private func entry(_ id: String, _ start: Int, _ end: Int? = nil, name: String? = nil) -> Entry {
        Entry(id: id, name: name, startMs: start, endMs: end, createdAt: "2026-12-17T10:00:00Z")
    }

    private func work(length: Int?, _ entries: [Entry]) -> RecordingWorkAnswer {
        RecordingWorkAnswer(
            original: "src_rec", durationMs: length, segments: entries,
            sound: RecordingWorkAnswer.Sound(speedPercent: 100, pauseMs: 0, semitones: 0, cents: 0, asRecorded: true),
            limits: RecordingWorkAnswer.Limits(minSpeedPercent: 25, maxSpeedPercent: 150, maxPauseMs: 3_000, maxSemitones: 12, maxCents: 50),
            removed: nil
        )
    }

    func off_testAMarkIsNoSegmentAndTheTwoAreCountedApart() {
        let kept = work(length: 4_000, [entry("a", 500), entry("b", 1_000, 3_000), entry("c", 3_000, 3_500)])
        XCTAssertNil(kept.segments[0].segment)
        XCTAssertEqual(kept.segments[1].segment, RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertEqual(kept.segmentCount, 2)
        XCTAssertEqual(kept.markCount, 1)
        XCTAssertEqual(work(length: nil, []).segmentCount, 0)
    }

    /// The row of «Отрезки» that is open: the saved segment whose ends are the loop's. One saved where the recording
    /// was known longer plays up to the sound this iPad has, and is still that row (0042, decision 5).
    func off_testTheSavedSegmentInTheLoopIsTheOneWithItsEnds() {
        let kept = work(length: 4_000, [entry("a", 500), entry("b", 1_000, 3_000), entry("c", 3_000, 9_000)])
        XCTAssertEqual(kept.saved(as: RecordingSegment(start: 1_000, end: 3_000), length: 4_000)?.id, "b")
        XCTAssertEqual(kept.saved(as: RecordingSegment(start: 3_000, end: 4_000), length: 4_000)?.id, "c", "held within the sound")
        XCTAssertNil(kept.saved(as: RecordingSegment(start: 1_000, end: 2_900), length: 4_000), "an edge moved: not saved")
        XCTAssertNil(kept.saved(as: RecordingSegment(start: 1_000, end: nil), length: 4_000), "its end still open")
        XCTAssertNil(kept.saved(as: RecordingSegment(start: 500, end: nil), length: 4_000), "a mark is no segment")
        XCTAssertNil(kept.saved(as: nil, length: 4_000))
    }

    func off_testTheEntryACallMadeIsTheOneTheListDidNotHave() {
        let before = [entry("a", 500), entry("c", 3_000, 3_500)]
        let after = work(length: 4_000, [entry("a", 500), entry("b", 1_000, 3_000), entry("c", 3_000, 3_500)])
        XCTAssertEqual(after.made(since: before)?.id, "b")
        XCTAssertNil(after.made(since: after.segments))
    }

    /// The player reads the length from the sound's file, music-core knows the one written when the recording was
    /// added and refuses a stretch past it: a segment is held within music-core's by the segment's own rule
    /// (`RecordingSegment.within`: the recording's ends, the least length); a mark stays at its point, the recording's
    /// very end too, and is only brought back to that end.
    func off_testAStretchIsHeldWithinTheLengthMusicCoreKnows() {
        let kept = work(length: 4_000, [])
        XCTAssertEqual(kept.held(RecordingSegment(start: 3_500, end: 4_001)), RecordingSegment(start: 3_500, end: 4_000))
        XCTAssertEqual(kept.held(RecordingSegment(start: -20, end: 300)), RecordingSegment(start: 0, end: 300))
        XCTAssertEqual(kept.held(RecordingSegment(start: 4_000, end: 4_100)),
                       RecordingSegment(start: 4_000 - RecordingSegment.least, end: 4_000), "the least segment, at the recording's end")
        let short = RecordingSegment(start: 3_990, end: 4_050)
        XCTAssertEqual(kept.held(short), short.within(4_000), "one rule, the segment's")
        XCTAssertEqual(kept.held(RecordingSegment(start: 1_000, end: nil)), RecordingSegment(start: 1_000, end: nil))
        XCTAssertEqual(kept.held(RecordingSegment(start: 4_000, end: nil)), RecordingSegment(start: 4_000, end: nil), "a mark at the very end")
        XCTAssertEqual(kept.held(RecordingSegment(start: 4_200, end: nil)), RecordingSegment(start: 4_000, end: nil))
        let any = RecordingSegment(start: 10, end: 999_999)
        XCTAssertEqual(work(length: nil, []).held(any), any, "no length known: as it is")
    }
}
