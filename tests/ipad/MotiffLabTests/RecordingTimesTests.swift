import XCTest
@testable import MotiffLab

/// A segment's exact times and length (canvas R-01, B-146; `RecordingSegment.tenth`, `length`), and what «Звук записи» offers within
/// music-core's limits (B-147).
final class RecordingTimesTests: XCTestCase {
    func testAnEdgesExactTimeHasTheTenthsOfItsSecond() {
        XCTAssertEqual(RecordingSegment.tenth(of: 12_437), 4)
        XCTAssertEqual(RecordingSegment.tenth(of: 25_800), 8)
        XCTAssertEqual(RecordingSegment.tenth(of: 59_999), 9)
        XCTAssertEqual(RecordingSegment.tenth(of: 0), 0)
    }

    /// The stage 2 screens check, S8: a segment's length is counted from its ends as their exact times write them, so
    /// «0:12,4–0:25,8» is «13,4 с» (R-01), not the 13,3 of the milliseconds between them.
    func testASegmentsLengthAddsUpWithItsExactEnds() {
        XCTAssertTrue(RecordingSegment.length(from: 12_437, to: 25_830) == (13, 4))
        XCTAssertTrue(RecordingSegment.length(from: 9_600, to: 23_000) == (13, 4))
        XCTAssertTrue(RecordingSegment.length(from: 0, to: 500) == (0, 5))
        XCTAssertTrue(RecordingSegment.length(from: 1_000, to: 61_099) == (60, 0))
        XCTAssertTrue(RecordingSegment.length(from: 3_000, to: 1_000) == (0, 0), "never less than nothing")
    }

    // MARK: - «Звук записи»

    private func limits(minSpeed: Int = 25, maxPause: Int = 3_000) -> RecordingWorkAnswer.Limits {
        RecordingWorkAnswer.Limits(minSpeedPercent: minSpeed, maxSpeedPercent: 150, maxPauseMs: maxPause, maxSemitones: 12, maxCents: 50)
    }

    func testThePanelOffersOnlyWhatTheLimitsAllow() {
        XCTAssertEqual(limits().pauses, [0, 1_000, 2_000, 3_000])
        XCTAssertEqual(limits(maxPause: 2_500).pauses, [0, 1_000, 2_000])
        XCTAssertEqual(limits(maxPause: 0).pauses, [0])
        XCTAssertEqual(limits().speeds, 25...150)
        XCTAssertEqual(limits(minSpeed: 60).speeds, 60...150, "the shelf's speed goes as far as music-core allows")
        XCTAssertEqual(limits().semitones, -12...12)
        XCTAssertEqual(limits().cents, -50...50)
    }

    func testAShiftOfThePitchIsWrittenWithItsSign() {
        XCTAssertEqual(RecordingWorkAnswer.Sound.signed(3), "+3")
        XCTAssertEqual(RecordingWorkAnswer.Sound.signed(-20), "\u{2212}20")
        XCTAssertEqual(RecordingWorkAnswer.Sound.signed(0), "0")
    }
}
