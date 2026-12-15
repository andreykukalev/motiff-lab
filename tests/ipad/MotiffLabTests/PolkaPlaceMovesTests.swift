import XCTest
@testable import MotiffLab

/// The place's moves on the shelf of «Полка» (canvas B-62, B-64; brief 4.3.12; PolkaPlaceMoves): with no phrases of the
/// musician's own, «Предыдущая фраза» goes to the stretch of the place's length before it, held at the piece's first bar
/// and none at its start; «±1 такт» takes a bar before and after, held within the piece's bars.
final class PolkaPlaceMovesTests: XCTestCase {
    func testPreviousIsTheStretchOfTheSameLengthBefore() {
        XCTAssertEqual(PolkaPlaceMoves.previous(first: 9, last: 16, firstBar: 1), 1...8)
        XCTAssertEqual(PolkaPlaceMoves.previous(first: 5, last: 5, firstBar: 1), 4...4)
    }

    func testPreviousStopsAtThePiecesFirstBar() {
        XCTAssertEqual(PolkaPlaceMoves.previous(first: 4, last: 11, firstBar: 1), 1...3)
        // A piece with a pickup numbers it 0.
        XCTAssertEqual(PolkaPlaceMoves.previous(first: 2, last: 5, firstBar: 0), 0...1)
    }

    func testPreviousAtThePiecesStartIsNone() {
        XCTAssertNil(PolkaPlaceMoves.previous(first: 1, last: 8, firstBar: 1))
        XCTAssertNil(PolkaPlaceMoves.previous(first: 0, last: 3, firstBar: 0))
    }

    func testAroundTakesABarBeforeAndAfter() {
        XCTAssertEqual(PolkaPlaceMoves.around(first: 5, last: 8, bars: 1...100), 4...9)
    }

    func testAroundIsHeldWithinThePiece() {
        XCTAssertEqual(PolkaPlaceMoves.around(first: 1, last: 8, bars: 1...103), 1...9)
        XCTAssertEqual(PolkaPlaceMoves.around(first: 100, last: 103, bars: 1...103), 99...103)
        XCTAssertEqual(PolkaPlaceMoves.around(first: 1, last: 1, bars: 1...1), 1...1)
    }
}
