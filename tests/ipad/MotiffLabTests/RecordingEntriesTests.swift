import XCTest
@testable import MotiffLab

/// The rules that read a recording's saved segments and marks from music-core's answer (2.0 stage 2; canvas B-148;
/// decision record 0042): which entry the segment in the loop is, which entry a call made, how many of each there
/// are, and what of a stretch music-core will hold to the length it knows.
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

    func testAMarkIsNoSegmentAndTheTwoAreCountedApart() {
        let kept = work(length: 4_000, [entry("a", 500), entry("b", 1_000, 3_000), entry("c", 3_000, 3_500)])
        XCTAssertNil(kept.segments[0].segment)
        XCTAssertEqual(kept.segments[1].segment, RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertEqual(kept.segmentCount, 2)
        XCTAssertEqual(kept.markCount, 1)
        XCTAssertEqual(work(length: nil, []).segmentCount, 0)
    }

    /// The row of «Отрезки» that is open: the saved segment whose ends are the loop's. One saved where the recording
    /// was known longer plays up to the sound this iPad has, and is still that row (0042, decision 5).
    func testTheSavedSegmentInTheLoopIsTheOneWithItsEnds() {
        let kept = work(length: 4_000, [entry("a", 500), entry("b", 1_000, 3_000), entry("c", 3_000, 9_000)])
        XCTAssertEqual(kept.saved(as: RecordingSegment(start: 1_000, end: 3_000), length: 4_000)?.id, "b")
        XCTAssertEqual(kept.saved(as: RecordingSegment(start: 3_000, end: 4_000), length: 4_000)?.id, "c", "held within the sound")
        XCTAssertNil(kept.saved(as: RecordingSegment(start: 1_000, end: 2_900), length: 4_000), "an edge moved: not saved")
        XCTAssertNil(kept.saved(as: RecordingSegment(start: 1_000, end: nil), length: 4_000), "its end still open")
        XCTAssertNil(kept.saved(as: RecordingSegment(start: 500, end: nil), length: 4_000), "a mark is no segment")
        XCTAssertNil(kept.saved(as: nil, length: 4_000))
    }

    func testTheEntryACallMadeIsTheOneTheListDidNotHave() {
        let before = [entry("a", 500), entry("c", 3_000, 3_500)]
        let after = work(length: 4_000, [entry("a", 500), entry("b", 1_000, 3_000), entry("c", 3_000, 3_500)])
        XCTAssertEqual(after.made(since: before)?.id, "b")
        XCTAssertNil(after.made(since: after.segments))
    }

    /// The player reads the length from the sound's file, music-core knows the one written when the recording was
    /// added: a stretch is brought within music-core's, which refuses one past it.
    func testAStretchIsBroughtWithinTheLengthMusicCoreKnows() throws {
        let kept = work(length: 4_000, [])
        let whole = try XCTUnwrap(kept.held(start: 3_500, end: 4_001))
        XCTAssertEqual([whole.start, whole.end], [3_500, 4_000])
        XCTAssertNil(kept.held(start: 4_000, end: 4_100), "nothing of it is left")
        let mark = try XCTUnwrap(kept.held(start: 4_200, end: nil))
        XCTAssertEqual(mark.start, 4_000)
        XCTAssertNil(mark.end)
        let before = try XCTUnwrap(kept.held(start: -20, end: 300))
        XCTAssertEqual([before.start, before.end], [0, 300])
        let unknown = try XCTUnwrap(work(length: nil, []).held(start: 10, end: 999_999))
        XCTAssertEqual(unknown.end, 999_999, "no length known: any stretch")
    }
}
