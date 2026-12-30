import XCTest
@testable import MotiffLab

/// The recording's wave as a sheet that scrolls down (canvas ZV-01, ZV-04, ZV-05; `RecordingWaveLayout`): the seconds of a row at each
/// width and scale, what shows however far it is scrolled, and where it is scrolled for a moment or a pinch.
final class RecordingWaveLayoutTests: XCTestCase {
    /// An 11″ iPad's landscape screen, 1106 points of wave; 18 rows of 2:54, two of them whole in the view.
    private func layout(across: Double = 1_194, height: Double = 600, closer: Double = 1, length: Int = 174_000) -> RecordingWaveLayout {
        RecordingWaveLayout(length: length, across: across, height: height, closer: closer)
    }

    func testARowOpensWithTenSecondsAndWithSevenWhereTheScreenIsNarrow() {
        XCTAssertEqual([layout().seconds, layout().rows.count, layout().whole], [10, 18, 2])
        XCTAssertEqual(layout().rows.width, 1_106)
        XCTAssertEqual(layout(across: 834).seconds, 7, "upright")
        XCTAssertEqual(layout(across: 834).margin, 24)
        XCTAssertEqual(layout(across: 590).seconds, 7, "half the screen")
        XCTAssertEqual(layout(across: 590).margin, 18)
    }

    func testTheScaleGoesByWholeSecondsAsFarAsTheBarsAndTheTimesAllow() {
        XCTAssertEqual(layout(closer: 2).seconds, 5)
        XCTAssertEqual(layout(closer: 50).seconds, 4, "a bar for each of the wave's levels")
        XCTAssertFalse(layout(closer: 50).canCloser)
        XCTAssertEqual(layout(closer: 0.01).seconds, 39)
        XCTAssertFalse(layout(closer: 0.01).canFarther)
        XCTAssertTrue(layout().canCloser && layout().canFarther)
        XCTAssertEqual(layout().kept(50), 2.5, "a pinch past the end does not have to come all the way back")
        XCTAssertEqual(layout().seconds(at: 0.5), 20)
    }

    func testTheMapsFrameHoldsTheRowsThatShowWholeFromEndToEnd() {
        let sheet = layout()
        XCTAssertEqual(sheet.shown(at: 0), 0..<20_000)
        XCTAssertEqual(sheet.shown(at: 188), 10_000..<30_000)
        XCTAssertEqual(sheet.shown(at: sheet.end), 154_000..<174_000, "ends with the recording")
        XCTAssertEqual(sheet.offset(from: 10_000), 188)
        XCTAssertEqual(sheet.offset(from: 500_000), sheet.end)
        for height in [560.0, 600, 634, 700] {
            let sheet = layout(height: height)
            XCTAssertEqual(sheet.offset(from: sheet.shown(at: sheet.end).lowerBound), sheet.end, "the frame led to the end shows the end, \(height)")
        }
        let short = layout(length: 8_000)
        XCTAssertEqual(short.end, 0)
        XCTAssertEqual(short.shown(at: 0), 0..<8_000)
    }

    func testAMomentsRowIsBroughtToTheTopUnlessItShows() {
        let sheet = layout()
        XCTAssertTrue(sheet.shows(19_000, at: 0))
        XCTAssertFalse(sheet.shows(20_000, at: 0))
        XCTAssertEqual(sheet.offset(showing: 25_000), 376)
        XCTAssertTrue(sheet.shows(25_000, at: 376))
        XCTAssertTrue(sheet.shows(174_000, at: sheet.end), "the last row at the sheet's end")
        XCTAssertFalse(sheet.shows(5_000, at: 188))
    }

    /// The moment between two spreading fingers stays under them.
    func testAPinchKeepsTheMomentUnderTheFingers() {
        let sheet = layout()
        let middle = sheet.top(of: 3) + 54
        let moment = sheet.moment(x: sheet.margin + 553, y: middle - 188, at: 188)
        XCTAssertEqual(moment, 35_000)
        let closer = layout(closer: 2)
        let offset = closer.offset(keeping: moment, into: 54, at: middle - 188)
        XCTAssertEqual(closer.top(of: closer.rows.row(of: moment)) + 54 - offset, middle - 188)
    }

    /// What stands over the segment: over the middle of its part in its first row, within the wave, its height over the bars.
    func testWhatStandsOverAStretchKeepsWithinTheWave() {
        let sheet = layout()
        let middle = sheet.margin + sheet.rows.x(of: 14_000, in: 1)
        let over = sheet.stands(over: 13_000..<15_000, width: 104, height: 90)
        XCTAssertEqual(over.middle, middle, accuracy: 0.001)
        XCTAssertEqual(over.x, middle - 52, accuracy: 0.001)
        XCTAssertEqual(over.y, sheet.top(of: 1) - 90)
        let first = sheet.stands(over: 0..<200, width: 330, height: 90)
        XCTAssertEqual(first.x, 0, "not past the left edge")
        XCTAssertGreaterThan(first.middle, first.x, "it still points at the stretch")
        XCTAssertEqual(sheet.stands(over: 9_900..<30_000, width: 330, height: 90).x, sheet.margin + sheet.rows.width - 330, "in its first row, not past the right edge")
        XCTAssertEqual(sheet.stands(over: 5_000..<5_000, width: 104, height: 90).middle, sheet.margin + sheet.rows.x(of: 5_000, in: 0), "a mark's point")
    }

    /// The plate of one sound over the wave's foot (#1453): a row under it does not show, and the sheet scrolls until it does.
    func testARowUnderThePlateDoesNotShow() {
        let clear = RecordingWaveLayout(length: 100_000, across: 1_194, height: 640, closer: 1)
        let covered = RecordingWaveLayout(length: 100_000, across: 1_194, height: 640, closer: 1, foot: 92)
        XCTAssertEqual([clear.whole, covered.whole], [3, 2])
        XCTAssertTrue(clear.shows(25_000, at: 0))
        XCTAssertFalse(covered.shows(25_000, at: 0))
        XCTAssertTrue(covered.shows(100_000, at: covered.end), "the last row too")
    }

    func testBeforeItsLengthOrItsRoomIsKnownThereIsOneRow() {
        let empty = RecordingWaveLayout(length: 0, across: 0, height: 0, closer: 1)
        XCTAssertEqual([empty.rows.count, empty.whole], [1, 1])
        XCTAssertEqual(empty.shown(at: 0), 0..<0)
        XCTAssertEqual(empty.end, 0)
    }
}
