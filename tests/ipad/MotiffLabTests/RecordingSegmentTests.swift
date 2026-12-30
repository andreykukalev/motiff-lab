import XCTest

@testable import MotiffLab

/// The segment of a recording picked up by ear (2.0 stage 2; brief 4.13.10, canvas B-145 and B-146): the rules of its two
/// edges in whole milliseconds. What plays of it is RecordingPlayerSegmentTests'.
final class RecordingSegmentTests: XCTestCase {
    private let length = 120_000

    func testFromHereStartsASegmentWithItsEndOpen() {
        let segment = RecordingSegment.from(12_000, length: length)
        XCTAssertEqual(segment, RecordingSegment(start: 12_000, end: nil))
        XCTAssertNil(segment.range, "nothing loops until it has its end")
        XCTAssertEqual(RecordingSegment.from(-5, length: length).start, 0)
        XCTAssertEqual(RecordingSegment.from(length, length: length).start, length - RecordingSegment.least, "E-recloop-1: room for an end")
    }

    func testUntilHereEndsItWhereTheSoundIs() {
        let open = RecordingSegment.from(12_000, length: length)
        let closed = RecordingSegment.until(26_000, after: open, length: length)
        XCTAssertEqual(closed, RecordingSegment(start: 12_000, end: 26_000))
        XCTAssertEqual(closed.range, 12_000.0..<26_000.0, "the model's selection, a millisecond its tick")
        XCTAssertEqual(RecordingSegment.until(9_000, after: nil, length: length), RecordingSegment(start: 0, end: 9_000), "with no start, from the recording's")
        XCTAssertEqual(
            RecordingSegment.until(5_000, after: open, length: length), RecordingSegment(start: 5_000, end: 12_000),
            "E-recloop-2: pressed before the start, the two moments in the order of time"
        )
        XCTAssertEqual(
            RecordingSegment.until(30_000, after: closed, length: length), RecordingSegment(start: 12_000, end: 30_000),
            "a segment that has its end takes the new one"
        )
    }

    /// E-recloop-3: a segment is never shorter than the least, a step.
    func testASegmentIsAtLeastOneStepLong() {
        let open = RecordingSegment.from(12_000, length: length)
        XCTAssertEqual(RecordingSegment.until(12_030, after: open, length: length), RecordingSegment(start: 12_000, end: 12_100))
        XCTAssertEqual(RecordingSegment.between(119_990, 119_995, length: length), RecordingSegment(start: 119_900, end: 120_000), "at the end, its start goes earlier")
        XCTAssertEqual(RecordingSegment.between(10, 20, length: 60), RecordingSegment(start: 0, end: 60), "a recording shorter than the least: all of it")
        XCTAssertNil(RecordingSegment.between(10, 20, length: 0).range, "a recording with no length has no segment to loop")
    }

    func testASegmentDrawnTakesItsTwoMomentsInAnyOrderWithinTheRecording() {
        XCTAssertEqual(RecordingSegment.between(30_000, 10_000, length: length), RecordingSegment(start: 10_000, end: 30_000))
        XCTAssertEqual(RecordingSegment.between(-400, 999_999, length: length), RecordingSegment(start: 0, end: length))
    }

    /// B-146: «Чуть раньше» and «Чуть позже» move an edge a tenth of a second. E-recloop-4: it stops at the recording's
    /// ends and the least segment from the other edge.
    func testAnEdgeMovesByAStepAndStopsAtTheRecordingAndTheOtherEdge() {
        let step = RecordingSegment.step
        XCTAssertEqual(step, 100)
        let segment = RecordingSegment(start: 12_400, end: 25_800)
        XCTAssertEqual(segment.moved(.start, by: -step, length: length), RecordingSegment(start: 12_300, end: 25_800))
        XCTAssertEqual(segment.moved(.start, by: step, length: length), RecordingSegment(start: 12_500, end: 25_800))
        XCTAssertEqual(segment.moved(.end, by: -step, length: length), RecordingSegment(start: 12_400, end: 25_700))
        XCTAssertEqual(segment.moved(.end, by: step, length: length), RecordingSegment(start: 12_400, end: 25_900))
        XCTAssertEqual(RecordingSegment(start: 50, end: 500).moved(.start, by: -step, length: length).start, 0)
        XCTAssertEqual(RecordingSegment(start: 50, end: 119_950).moved(.end, by: step, length: length).end, length)
        let short = RecordingSegment(start: 1_000, end: 1_150)
        XCTAssertEqual(short.moved(.start, by: step, length: length), RecordingSegment(start: 1_050, end: 1_150), "the end never moves for the start")
        XCTAssertEqual(short.moved(.end, by: -step, length: length), RecordingSegment(start: 1_000, end: 1_100))
        XCTAssertEqual(short.moved(.end, by: -5_000, length: length), RecordingSegment(start: 1_000, end: 1_100), "never past the other edge")
    }

    func testAnOpenEndHasNothingToMoveAndItsStartLeavesRoom() {
        let open = RecordingSegment.from(12_000, length: length)
        XCTAssertEqual(open.moved(.end, by: RecordingSegment.step, length: length), open)
        XCTAssertEqual(open.moved(.start, by: -RecordingSegment.step, length: length).start, 11_900)
        XCTAssertEqual(RecordingSegment(start: 119_850, end: nil).moved(.start, by: RecordingSegment.step, length: length).start, 119_900)
    }

    func testASegmentReadBackIsHeldWithinTheRecording() {
        let kept = RecordingSegment(start: 12_400, end: 25_800)
        XCTAssertEqual(kept.within(length), kept)
        XCTAssertEqual(RecordingSegment(start: 500_000, end: 900_000).within(length), RecordingSegment(start: 119_900, end: 120_000))
        XCTAssertEqual(RecordingSegment(start: 500_000, end: nil).within(length), RecordingSegment(start: 119_900, end: nil))
    }
}
