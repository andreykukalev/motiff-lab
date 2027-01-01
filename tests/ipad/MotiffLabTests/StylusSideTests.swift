import XCTest

@testable import MotiffLab

/// StylusSide: on which side of the screen the pencil's sign stands, opposite the hand that writes (canvas ST-02, ST-19).
@MainActor
final class StylusSideTests: XCTestCase {
    private let defaults = UserDefaults(suiteName: "StylusSideTests")!

    override func setUp() async throws {
        defaults.removePersistentDomain(forName: "StylusSideTests")
    }

    /// «Рука» of «Настройки» wins over the lean of the stylus (#1303).
    func testTheHandChosenWinsOverTheLean() async {
        let side = StylusSide(defaults: defaults)
        WritingHand.left.choose(in: defaults)
        XCTAssertTrue(side.leftHand)
        await until(5) { side.onRight }
        XCTAssertTrue(side.onRight)
        side.writes(leaning: 0.5)
        XCTAssertTrue(side.leftHand)
        WritingHand.byLean.choose(in: defaults)
        XCTAssertFalse(side.leftHand, "the stylus tells again")
        XCTAssertFalse(StylusSide(defaults: defaults).leftHand)
    }

    func testItStandsOppositeTheHandAndNeverMovesWhileItIsSeen() {
        let side = StylusSide(defaults: defaults)
        side.writes(leaning: 0.5)
        side.settle()
        XCTAssertFalse(side.onRight, "a right hand")
        side.writes(leaning: -0.5)
        XCTAssertFalse(side.onRight, "while it is seen it stays")
        side.settle()
        XCTAssertTrue(side.onRight, "the pencil turned on again")
        side.writes(leaning: 0.02)
        side.settle()
        XCTAssertTrue(side.onRight, "held upright it tells no hand")
        XCTAssertTrue(StylusSide(defaults: defaults).onRight, "kept on the iPad")
    }
}
