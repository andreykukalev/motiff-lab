import XCTest
@testable import MotiffLab

/// The recording's wave drawn close (2.0 stage 2; canvas B-146): the buttons' steps between the whole recording and
/// the closest scale, a segment shown close at once, a pinch, a drag, the row paging on to the sound, the exact time
/// of an edge (`RecordingWaveZoom`); and what «Звук записи» offers within music-core's limits (B-147).
final class RecordingWaveZoomTests: XCTestCase {
    /// B-145's second (28.25 points) and B-146's bars every 6 points: the closest scale draws a bar for each 20 ms.
    private let scales = RecordingWaveZoom.Scales(whole: 28.25, barStep: 6)
    private let width = 1130.0
    private let length = 198_000

    private func closer(_ zoom: RecordingWaveZoom?, segment: Range<Int>? = nil, moment: Int = 42_000) -> RecordingWaveZoom {
        RecordingWaveZoom.closer(than: zoom, segment: segment, moment: moment, width: width, scales)
    }

    func off_testEachStepCloserShowsHalfAsMuchUpToABarForEachFineLevel() {
        XCTAssertEqual(scales.closest, 300)
        let first = closer(nil)
        XCTAssertEqual(first, RecordingWaveZoom(secondWidth: 56.5, centre: 42_000), "about where the sound is")
        XCTAssertEqual(first.span(width: width), 20_000)
        XCTAssertEqual(first.start(width: width, length: length), 32_000)
        XCTAssertEqual(first.seconds(width: width, length: length), 20)
        let second = closer(first)
        XCTAssertEqual(second.span(width: width), 10_000)
        XCTAssertEqual(second.centre, 42_000, "a step keeps the middle of the row")
        let closest = closer(closer(closer(second)))
        XCTAssertEqual(closest.secondWidth, 300)
        XCTAssertEqual(closest.span(width: width), 3_767)
        XCTAssertTrue(RecordingWaveZoom.canCloser(than: nil, scales))
        XCTAssertTrue(RecordingWaveZoom.canCloser(than: second, scales))
        XCTAssertFalse(RecordingWaveZoom.canCloser(than: closest, scales))
        XCTAssertEqual(closer(closest), closest)
    }

    func off_testEachStepFartherGoesBackTheSameStepsAndThenToTheWholeRecording() {
        let closest = RecordingWaveZoom(secondWidth: 300, centre: 42_000)
        XCTAssertEqual(closest.farther(scales)?.secondWidth, 226)
        XCTAssertEqual(closest.farther(scales)?.farther(scales)?.secondWidth, 113)
        XCTAssertNil(RecordingWaveZoom(secondWidth: 56.5, centre: 42_000).farther(scales), "the first step back is the whole recording")
        let pinched = RecordingWaveZoom(secondWidth: 80, centre: 42_000)
        XCTAssertEqual(closer(pinched).secondWidth, 113, "from between two steps: the next one")
        XCTAssertEqual(pinched.farther(scales)?.secondWidth, 56.5)
    }

    /// B-146: the segment 0:12,4–0:25,8 is shown in 18 seconds from about 0:10.
    func off_testAWholeSegmentIsShownCloseAtOnceWithRoomAtEitherSide() {
        let shown = closer(nil, segment: 12_400..<25_800)
        XCTAssertEqual(shown.centre, 19_100)
        XCTAssertEqual(shown.seconds(width: width, length: length), 18)
        XCTAssertEqual(shown.start(width: width, length: length) / 1000, 10)
        XCTAssertTrue(shown.holds(12_400, width: width, length: length))
        XCTAssertTrue(shown.holds(25_800, width: width, length: length))
        let long = closer(nil, segment: 0..<120_000)
        XCTAssertEqual(long.secondWidth, 56.5, "a segment longer than a step shows: the step, about its middle")
        XCTAssertEqual(long.centre, 60_000)
        XCTAssertEqual(closer(nil, segment: 12_000..<12_100).secondWidth, 300, "never closer than the closest")
    }

    func off_testTheRowStaysWithinTheRecording() {
        let zoom = RecordingWaveZoom(secondWidth: 56.5, centre: 42_000)
        XCTAssertEqual(RecordingWaveZoom(secondWidth: 56.5, centre: 3_000).start(width: width, length: length), 0)
        XCTAssertEqual(RecordingWaveZoom(secondWidth: 56.5, centre: 197_000).start(width: width, length: length), 178_000)
        XCTAssertEqual(zoom.start(width: width, length: 8_000), 0, "a recording shorter than the row starts it")
        XCTAssertEqual(zoom.seconds(width: width, length: 8_000), 8)
        XCTAssertEqual(zoom.rows(width: width, length: 8_000).range(of: 0), 0..<8_000)
        XCTAssertEqual(zoom.rows(width: width, length: length).range(of: 0), 32_000..<52_000)
        XCTAssertEqual(zoom.rows(width: width, length: length).count, 1)
    }

    func off_testADragMovesTheRowAndAPinchItsScale() {
        let zoom = RecordingWaveZoom(secondWidth: 56.5, centre: 42_000)
        XCTAssertEqual(zoom.dragged(by: 113, width: width, length: length).centre, 40_000, "to the right: what is earlier")
        XCTAssertEqual(zoom.dragged(by: -113, width: width, length: length).centre, 44_000)
        XCTAssertEqual(zoom.dragged(by: 90_000, width: width, length: length).centre, 10_000, "no further than the start")
        XCTAssertEqual(zoom.dragged(by: -90_000, width: width, length: length).centre, 188_000)
        XCTAssertEqual(RecordingWaveZoom(secondWidth: 56.5, centre: 0).dragged(by: -113, width: width, length: length).centre, 12_000,
                       "from the row as it stood, not from a middle outside the recording")
        XCTAssertEqual(zoom.pinched(from: 56.5, by: 2, scales).secondWidth, 113)
        XCTAssertEqual(zoom.pinched(from: 56.5, by: 100, scales).secondWidth, 300)
        XCTAssertEqual(zoom.pinched(from: 56.5, by: 0.1, scales).secondWidth, 28.25)
        XCTAssertNil(zoom.pinched(from: 56.5, by: 0.1, scales).settled(scales), "pinched back to the whole recording")
        XCTAssertEqual(zoom.pinched(from: 56.5, by: 2, scales).settled(scales)?.secondWidth, 113)
    }

    func off_testTheRowPagesOnWhenTheSoundLeavesIt() {
        let zoom = RecordingWaveZoom(secondWidth: 56.5, centre: 42_000)
        XCTAssertEqual(zoom.following(40_000, width: width, length: length), zoom, "the sound in the row: it stays")
        XCTAssertEqual(zoom.following(52_000, width: width, length: length), zoom)
        XCTAssertEqual(zoom.following(52_500, width: width, length: length).start(width: width, length: length), 50_500,
                       "past its end: the sound a tenth of the row in")
        XCTAssertEqual(zoom.following(10_000, width: width, length: length).start(width: width, length: length), 8_000)
        XCTAssertEqual(zoom.following(197_000, width: width, length: length).start(width: width, length: length), 178_000)
    }

    /// E-recscreen-16: under the finger that moves the row, a look for the playing sound changes nothing, so the row is
    /// not taken back to the sound and «Вернуться к игре» does not come and go; with the finger off, the row follows
    /// as before the look, and again once the sound is in it.
    func off_testALookForThePlayingSoundLeavesTheRowUnderTheFingerAlone() {
        XCTAssertNil(RecordingWaveZoom.follows(true, dragged: true, inView: false), "dragged away from the sound: not paged back")
        XCTAssertNil(RecordingWaveZoom.follows(false, dragged: true, inView: true))
        XCTAssertEqual(RecordingWaveZoom.follows(true, dragged: false, inView: false), true, "the sound left the row by itself: it pages on")
        XCTAssertEqual(RecordingWaveZoom.follows(false, dragged: false, inView: false), false, "moved away by the musician: it stays")
        XCTAssertEqual(RecordingWaveZoom.follows(false, dragged: false, inView: true), true, "the sound is in the row again")
    }

    func off_testAnEdgesExactTimeHasTheTenthsOfItsSecond() {
        XCTAssertEqual(RecordingSegment.tenth(of: 12_437), 4)
        XCTAssertEqual(RecordingSegment.tenth(of: 25_800), 8)
        XCTAssertEqual(RecordingSegment.tenth(of: 59_999), 9)
        XCTAssertEqual(RecordingSegment.tenth(of: 0), 0)
    }

    /// The stage 2 screens check, S8: a segment's length is counted from its ends as their exact times write them, so
    /// «0:12,4–0:25,8» is «13,4 с» (R-01), not the 13,3 of the milliseconds between them.
    func off_testASegmentsLengthAddsUpWithItsExactEnds() {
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

    func off_testThePanelOffersOnlyWhatTheLimitsAllow() {
        XCTAssertEqual(limits().pauses, [0, 1_000, 2_000, 3_000])
        XCTAssertEqual(limits(maxPause: 2_500).pauses, [0, 1_000, 2_000])
        XCTAssertEqual(limits(maxPause: 0).pauses, [0])
        XCTAssertEqual(limits().speeds, 25...150)
        XCTAssertEqual(limits(minSpeed: 60).speeds, 60...150, "the shelf's speed goes as far as music-core allows")
        XCTAssertEqual(limits().semitones, -12...12)
        XCTAssertEqual(limits().cents, -50...50)
    }

    func off_testAShiftOfThePitchIsWrittenWithItsSign() {
        XCTAssertEqual(RecordingWorkAnswer.Sound.signed(3), "+3")
        XCTAssertEqual(RecordingWorkAnswer.Sound.signed(-20), "\u{2212}20")
        XCTAssertEqual(RecordingWorkAnswer.Sound.signed(0), "0")
    }
}
