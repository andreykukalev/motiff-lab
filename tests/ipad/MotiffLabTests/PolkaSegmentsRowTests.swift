import XCTest

@testable import MotiffLab

/// Segments share their row by their words (S11 of the 1.22 screen check: «Две рядом» touched its sides when each of
/// «Целиком | По ширине | Две рядом» had a third): all of one width where that holds the widest, else each keeps its own width and an equal share of the room left, or gives
/// up the same share of its own when the room is short.
final class PolkaSegmentsRowTests: XCTestCase {
    func testAllAreOfOneWidthWhereItHoldsTheWidest() {
        XCTAssertEqual(PolkaSegmentsRow.widths([140, 100], spacing: 2, room: 302), [150, 150], "«Готовые ответы | Разговор»")
        XCTAssertEqual(PolkaSegmentsRow.widths([152, 100], spacing: 2, room: 302), [176, 124])
    }

    func testEachKeepsItsOwnWidthAndAnEqualShareOfTheRest() {
        XCTAssertEqual(PolkaSegmentsRow.widths([60, 100, 80], spacing: 2, room: 274), [70, 110, 90])
    }

    func testShortOfRoomEachGivesUpTheSameShareOfItsOwn() {
        XCTAssertEqual(PolkaSegmentsRow.widths([60, 120], spacing: 0, room: 90), [30, 60])
        XCTAssertEqual(PolkaSegmentsRow.widths([60, 120], spacing: 10, room: 5), [0, 0], "never less than nothing")
    }

    func testTheyFillTheRoomWhole() {
        let widths = PolkaSegmentsRow.widths([44, 52, 61, 70], spacing: 2, room: 400)
        XCTAssertEqual(widths.reduce(0, +) + 2 * 3, 400, accuracy: 0.001)
    }
}
