import XCTest

@testable import MotiffLab

/// A window pulled down by its bar (PolkaWindow; kit rules, «Окно над нотами»; IN-05, IN-47): it follows the finger, and where
/// it is let go says whether it closes.
@MainActor
final class PolkaWindowTests: XCTestCase {
    private func window() -> PolkaWindowPull {
        let pull = PolkaWindowPull()
        pull.stands(at: 24, of: 1000)
        return pull
    }

    /// The window's top edge is measured from the screen's top, the clock's place with it.
    func testAWindowLetGoBelowAQuarterOfTheScreenCloses() {
        XCTAssertFalse(PolkaWindowPull.closes(at: 250, of: 1000))
        XCTAssertTrue(PolkaWindowPull.closes(at: 251, of: 1000))
        var closed = 0
        let pull = window()
        pull.follow(226)
        pull.letGo(still: true) { closed += 1 }
        XCTAssertEqual(closed, 0)
        pull.follow(227)
        pull.letGo(still: true) { closed += 1 }
        XCTAssertEqual(closed, 1)
        pull.letGo(still: true) { closed += 1 }
        XCTAssertEqual(closed, 1, "closed once")
    }

    func testLetGoSoonerItGoesBackAndNeverOverItsPlace() {
        let pull = window()
        pull.follow(-40)
        XCTAssertEqual(pull.down, 0)
        pull.follow(120)
        XCTAssertEqual(pull.down, 120)
        pull.letGo(still: true) { XCTFail("not far enough") }
        pull.comesBack(still: true)
        XCTAssertEqual(pull.down, 0)
    }

    /// The touch ends after the window is let go: it does not come back on its way out, and stands at its place the next time.
    func testAWindowOnItsWayOutDoesNotComeBack() {
        let pull = window()
        pull.follow(400)
        pull.letGo(still: true) {}
        pull.comesBack(still: true)
        pull.follow(10)
        XCTAssertEqual(pull.down, 400)
        pull.rest()
        XCTAssertEqual(pull.down, 0)
    }

    /// The ×, which goes along under the finger, is not pressed by a pull; a press that slipped still is one.
    func testAPullCarriesTheButtonItBeganOn() {
        let pull = window()
        pull.follow(PolkaBehavior.touchSlop - PolkaMeasure.dragStart)
        XCTAssertFalse(pull.carries)
        pull.follow(PolkaBehavior.touchHold)
        XCTAssertTrue(pull.carries)
        pull.follow(0)
        XCTAssertTrue(pull.carries, "brought back under the same finger")
        pull.comesBack(still: true)
        XCTAssertFalse(pull.carries, "the next touch presses")
    }
}
