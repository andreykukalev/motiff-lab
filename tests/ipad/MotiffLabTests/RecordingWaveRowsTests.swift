import XCTest
@testable import MotiffLab

/// The rules of the recording's screen that hold no sound (2.0 stage 2; canvas B-145): the wave laid out in rows of
/// whole seconds, a second as wide in each, with the moments, the touches and the time written under them
/// (`RecordingWaveRows`); and the presses of «Отсюда» and «Досюда» that count (`RecordingMarkPresses`).
final class RecordingWaveRowsTests: XCTestCase {
    /// B-145: a row of 1130 points holds 40 seconds; B-147: one of 754 points holds 26.
    private func rows(_ length: Int, width: Double = 1130) -> RecordingWaveRows {
        RecordingWaveRows(length: length, width: width, secondWidth: 28.25)
    }

    func testARowHoldsAsManyWholeSecondsAsItsWidthAndTheLastEndsWithTheRecording() {
        let landscape = rows(198_000)
        XCTAssertEqual(landscape.rowLength, 40_000)
        XCTAssertEqual(landscape.count, 5)
        XCTAssertEqual(landscape.range(of: 0), 0..<40_000)
        XCTAssertEqual(landscape.range(of: 4), 160_000..<198_000)
        XCTAssertEqual(rows(198_000, width: 754).rowLength, 26_000, "portrait: fewer seconds a row, as wide each")
        XCTAssertEqual(rows(198_000, width: 754).count, 8)
        XCTAssertEqual(rows(80_000).count, 2, "a recording that ends with a row adds no empty one")
        XCTAssertEqual(rows(0).count, 1, "one row before the length is known")
        XCTAssertEqual(rows(0).range(of: 0), 0..<0)
        XCTAssertEqual(rows(5_000, width: 10).rowLength, 1_000, "never less than a second a row")
    }

    func testAMomentStandsInItsRowAndTheRecordingsEndInTheLast() {
        let landscape = rows(198_000)
        XCTAssertEqual(landscape.row(of: 0), 0)
        XCTAssertEqual(landscape.row(of: 39_999), 0)
        XCTAssertEqual(landscape.row(of: 40_000), 1)
        XCTAssertEqual(landscape.row(of: 198_000), 4)
        XCTAssertEqual(landscape.row(of: 500_000), 4)
        XCTAssertEqual(landscape.x(of: 19_000, in: 0), 536.75)
        XCTAssertEqual(landscape.x(of: 19_000, in: 1), 0, "a moment before the row stands at its left")
        XCTAssertEqual(landscape.x(of: 90_000, in: 1), 1130, "one after it at its right")
    }

    func testASegmentCoversThePartOfEachRowItReaches() {
        let landscape = rows(198_000)
        XCTAssertEqual(landscape.span(of: 12_000..<26_000, in: 0), 339.0..<734.5)
        XCTAssertNil(landscape.span(of: 12_000..<26_000, in: 1))
        XCTAssertEqual(landscape.span(of: 30_000..<50_000, in: 0), 847.5..<1130.0, "over a row's end: to the end here")
        XCTAssertEqual(landscape.span(of: 30_000..<50_000, in: 1), 0.0..<282.5, "and from the start of the next")
        XCTAssertNil(landscape.span(of: 30_000..<40_000, in: 1), "a segment that ends with a row does not reach the next")
    }

    func testATouchPutsTheSoundAtTheMomentUnderItWithinTheRowsStretch() {
        let landscape = rows(198_000)
        XCTAssertEqual(landscape.moment(at: 565, in: 1), 60_000)
        XCTAssertEqual(landscape.moment(at: -20, in: 2), 80_000)
        XCTAssertEqual(landscape.moment(at: 5_000, in: 2), 120_000)
        XCTAssertEqual(landscape.moment(at: 1130, in: 4), 198_000, "past the recording's end in the last row: its end")
        XCTAssertEqual(rows(0, width: 0).moment(at: 10, in: 0), 0)
    }

    func testTheLastRowDrawsOnlyTheBarsOfItsStretch() {
        let landscape = rows(198_000)
        XCTAssertEqual(landscape.bars(in: 0, of: 282), 282)
        XCTAssertEqual(landscape.bars(in: 4, of: 282), 268)
        XCTAssertEqual(rows(0).bars(in: 0, of: 282), 0)
    }

    func testTheTimeIsWrittenEveryTenSecondsFromTheRowsStartAndAtItsEnd() {
        let landscape = rows(198_000)
        XCTAssertEqual(landscape.labels(of: 0), [0, 10_000, 20_000, 30_000, 40_000])
        XCTAssertEqual(landscape.labels(of: 4), [160_000, 170_000, 180_000, 190_000, 198_000])
        XCTAssertEqual(rows(198_000, width: 754).labels(of: 0), [0, 10_000, 20_000, 26_000])
        XCTAssertEqual(rows(43_000).labels(of: 1), [40_000], "an end too near the label before it is not written")
        XCTAssertEqual(rows(0).labels(of: 0), [0])
    }

    func testAPressThatFollowsAnotherAtOnceDoesNotCount() {
        var presses = RecordingMarkPresses()
        XCTAssertTrue(presses.counts(at: 100))
        XCTAssertFalse(presses.counts(at: 100.05), "a finger that bounced")
        XCTAssertFalse(presses.counts(at: 100.29), "still within the gap of the press that counted")
        XCTAssertTrue(presses.counts(at: 100.3))
        XCTAssertFalse(presses.counts(at: 100.5))
        XCTAssertTrue(presses.counts(at: 100.6), "the gap is from the last press that counted, not the last press")
    }
}
