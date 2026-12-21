import XCTest

@testable import MotiffLab

/// The notes' page margin under their last system (Andrei's answer 2 of 18.12; PolkaPieceMargin): «Вернуться к курсору» and
/// the page in view stand in it, never over a note, so it holds a touch target, and the pages laid out for the screen
/// («Ноты крупнее») leave it as they leave the top bar, the strip and the shelf.
@MainActor
final class PolkaPieceMarginTests: XCTestCase {
    func testTheMarginHoldsATouchTarget() {
        XCTAssertGreaterThanOrEqual(PolkaPieceMargin.height, PolkaSize.touchMin)
    }

    func testThePagesForTheScreenLeaveTheMargin() {
        XCTAssertEqual(PolkaPieceScreen.pageRoom.strips,
                       PolkaSize.topbar + PolkaMeasure.stripBeforePupitr + PolkaSize.shelf + PolkaPieceMargin.height,
                       "the room of «Ноты крупнее» is the notes' view, which ends over the margin")
    }
}
