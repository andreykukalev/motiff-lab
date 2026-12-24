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

    func off_testARowHoldsAsManyWholeSecondsAsItsWidthAndTheLastEndsWithTheRecording() {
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

    func off_testAMomentStandsInItsRowAndTheRecordingsEndInTheLast() {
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

    func off_testASegmentCoversThePartOfEachRowItReaches() {
        let landscape = rows(198_000)
        XCTAssertEqual(landscape.span(of: 12_000..<26_000, in: 0), 339.0..<734.5)
        XCTAssertNil(landscape.span(of: 12_000..<26_000, in: 1))
        XCTAssertEqual(landscape.span(of: 30_000..<50_000, in: 0), 847.5..<1130.0, "over a row's end: to the end here")
        XCTAssertEqual(landscape.span(of: 30_000..<50_000, in: 1), 0.0..<282.5, "and from the start of the next")
        XCTAssertNil(landscape.span(of: 30_000..<40_000, in: 1), "a segment that ends with a row does not reach the next")
    }

    func off_testATouchPutsTheSoundAtTheMomentUnderItWithinTheRowsStretch() {
        let landscape = rows(198_000)
        XCTAssertEqual(landscape.moment(at: 565, in: 1), 60_000)
        XCTAssertEqual(landscape.moment(at: -20, in: 2), 80_000)
        XCTAssertEqual(landscape.moment(at: 5_000, in: 2), 120_000)
        XCTAssertEqual(landscape.moment(at: 1130, in: 4), 198_000, "past the recording's end in the last row: its end")
        XCTAssertEqual(rows(0, width: 0).moment(at: 10, in: 0), 0)
    }

    func off_testTheLastRowDrawsOnlyTheBarsOfItsStretch() {
        let landscape = rows(198_000)
        XCTAssertEqual(landscape.bars(in: 0, of: 282), 282)
        XCTAssertEqual(landscape.bars(in: 4, of: 282), 268)
        XCTAssertEqual(rows(0).bars(in: 0, of: 282), 0)
    }

    func off_testTheTimeIsWrittenAtEveryRoundTenSecondsOfARowAndAtItsEnd() {
        let landscape = rows(198_000)
        XCTAssertEqual(landscape.labelEvery, 10_000)
        XCTAssertEqual(landscape.labels(of: 0), [0, 10_000, 20_000, 30_000, 40_000])
        XCTAssertEqual(landscape.labels(of: 4), [160_000, 170_000, 180_000, 190_000, 198_000])
        XCTAssertEqual(rows(198_000, width: 754).labels(of: 0), [0, 10_000, 20_000, 26_000])
        XCTAssertEqual(rows(198_000, width: 754).labels(of: 1), [30_000, 40_000, 50_000], "B-147: a row from 0:26 has the round tens")
        XCTAssertEqual(rows(198_000, width: 754).labels(of: 2), [60_000, 70_000, 78_000])
        XCTAssertEqual(rows(43_000).labels(of: 1), [40_000], "an end too near the label before it is not written")
        XCTAssertEqual(rows(0).labels(of: 0), [0])
    }

    /// B-146: the wave drawn close is one row that shows a stretch of the recording.
    func off_testTheOneRowDrawnCloseShowsAStretchFromItsOrigin() {
        let close = RecordingWaveRows(length: 198_000, width: 1130, stretch: 20_000, from: 10_000)
        XCTAssertEqual(close.count, 1)
        XCTAssertEqual(close.range(of: 0), 10_000..<30_000)
        XCTAssertEqual(close.row(of: 5_000), 0)
        XCTAssertEqual(close.row(of: 150_000), 0)
        XCTAssertEqual(close.x(of: 20_000, in: 0), 565)
        XCTAssertEqual(close.x(of: 5_000, in: 0), 0)
        XCTAssertEqual(close.moment(at: 565, in: 0), 20_000)
        XCTAssertEqual(close.span(of: 12_000..<26_000, in: 0), 113.0..<904.0)
        XCTAssertNil(close.span(of: 40_000..<50_000, in: 0))
        XCTAssertEqual(close.bars(in: 0, of: 188), 188)
        XCTAssertEqual(RecordingWaveRows(length: 8_000, width: 1130, stretch: 20_000, from: 0).bars(in: 0, of: 188), 76,
                       "a recording shorter than the row: only its bars")
    }

    func off_testAnEdgeAndTheSoundAreDrawnOnlyInTheRowThatHoldsThem() {
        let landscape = rows(198_000)
        XCTAssertTrue(landscape.holds(39_999, in: 0))
        XCTAssertFalse(landscape.holds(40_000, in: 0), "a moment between two rows is the next one's")
        XCTAssertTrue(landscape.holds(40_000, in: 1))
        XCTAssertTrue(landscape.holds(198_000, in: 4), "the recording's end is in the last row")
        let close = RecordingWaveRows(length: 198_000, width: 1130, stretch: 20_000, from: 10_000)
        XCTAssertTrue(close.holds(10_000, in: 0))
        XCTAssertTrue(close.holds(30_000, in: 0), "the row's two ends are in it")
        XCTAssertFalse(close.holds(9_999, in: 0), "what the row does not show is not drawn at its edge")
        XCTAssertFalse(close.holds(30_001, in: 0))
    }

    func off_testTheCloserTheWaveTheMoreOftenTheTimeIsWrittenAndOnlyRoundTimes() {
        let close = RecordingWaveRows(length: 198_000, width: 1130, stretch: 20_000, from: 10_300)
        XCTAssertEqual(close.labelEvery, 2_000, "B-146: every two seconds")
        XCTAssertEqual(close.labels(of: 0), Array(stride(from: 12_000, through: 30_000, by: 2_000)), "no time at the row's own ends")
        XCTAssertEqual(RecordingWaveRows(length: 198_000, width: 1130, stretch: 10_000, from: 0).labelEvery, 1_000)
        XCTAssertEqual(RecordingWaveRows(length: 198_000, width: 1130, stretch: 5_000, from: 0).labelEvery, 500)
        XCTAssertEqual(RecordingWaveRows(length: 198_000, width: 1130, stretch: 3_767, from: 42_100).labels(of: 0),
                       [42_500, 43_000, 43_500, 44_000, 44_500, 45_000, 45_500])
    }

    func off_testAVideosWholeSoundInOneRowIsWrittenAtALongerStepTheLongerItIs() {
        // Its one row is the whole video (PolkaVideoSoundWave); the kit's gap between two times is 100 points.
        func video(_ length: Int) -> RecordingWaveRows {
            RecordingWaveRows(length: length, width: 856, stretch: length, from: 0)
        }
        XCTAssertEqual(video(400_000).labels(of: 0), [0, 60_000, 120_000, 180_000, 240_000, 300_000, 360_000], "B-152: 6:40 every minute")
        XCTAssertEqual(video(7_200_000).labels(of: 0), [0, 1_800_000, 3_600_000, 5_400_000, 7_200_000], "two hours: every half hour")
        XCTAssertEqual(video(36_000_000).labelEvery, 3_600_000, "ten hours: every hour")
        XCTAssertEqual(video(3_000).labelEvery, 500, "a short clip as a row drawn close")
    }

    /// E-recscreen-30 (the stage 2 screens check, S2): a time under a row that a handle's ring or a bracket would cover
    /// is not written; one clear of them is.
    func off_testATimeUnderARingOrABracketGivesWay() {
        let ring = [270.0...300.0]
        XCTAssertFalse(RecordingWaveRows.clear(of: ring, from: 282, width: 30, trailing: false), "«0:10» under the ring")
        XCTAssertFalse(RecordingWaveRows.clear(of: ring, from: 260, width: 30, trailing: false), "the ring over its end")
        XCTAssertTrue(RecordingWaveRows.clear(of: ring, from: 300, width: 30, trailing: false), "just past it")
        XCTAssertTrue(RecordingWaveRows.clear(of: ring, from: 270, width: 30, trailing: true), "written to its left, up to it")
        XCTAssertFalse(RecordingWaveRows.clear(of: ring, from: 310, width: 30, trailing: true), "the row's end under it")
        XCTAssertTrue(RecordingWaveRows.clear(of: [], from: 282, width: 30, trailing: false), "with no segment every time")
        XCTAssertFalse(RecordingWaveRows.clear(of: [0.0...10.0, 270.0...300.0], from: 282, width: 30, trailing: false), "any of them")
    }

    func off_testTheRowsFollowThePlayingSoundUntilTheMusicianScrollsItsRowAway() {
        XCTAssertTrue(RecordingWaveRows.follows(true, row: 1, entered: false, seen: [0, 1, 2]))
        XCTAssertTrue(RecordingWaveRows.follows(true, row: 3, entered: true, seen: [0, 1, 2]), "the sound enters a row out of view: the rows go with it")
        XCTAssertFalse(RecordingWaveRows.follows(true, row: 1, entered: false, seen: [3, 4]), "the musician scrolled the sound's row away")
        XCTAssertFalse(RecordingWaveRows.follows(false, row: 2, entered: true, seen: [3, 4]), "and the rows stay as the sound goes on")
        XCTAssertTrue(RecordingWaveRows.follows(false, row: 3, entered: true, seen: [3, 4]), "until its row is in view again")
        XCTAssertTrue(RecordingWaveRows.follows(true, row: 1, entered: false, seen: []), "which rows are in view is not known yet")
        XCTAssertFalse(RecordingWaveRows.follows(false, row: 1, entered: false, seen: []))
    }

    func off_testAPressThatFollowsAnotherAtOnceDoesNotCount() {
        var presses = RecordingMarkPresses()
        XCTAssertTrue(presses.counts(at: 100))
        XCTAssertFalse(presses.counts(at: 100.05), "a finger that bounced")
        XCTAssertFalse(presses.counts(at: 100.29), "still within the gap of the press that counted")
        XCTAssertTrue(presses.counts(at: 100.3))
        XCTAssertFalse(presses.counts(at: 100.5))
        XCTAssertTrue(presses.counts(at: 100.6), "the gap is from the last press that counted, not the last press")
    }
}
