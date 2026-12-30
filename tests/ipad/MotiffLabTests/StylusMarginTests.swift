import XCTest

@testable import MotiffLab

/// StylusMargin: when «назад» shows beside the notes, on which margin, and where (canvas ST-02, ST-03, ST-19).
@MainActor
final class StylusMarginTests: XCTestCase {
    private let defaults = UserDefaults(suiteName: "StylusMarginTests")!
    private let sheet = StylusMargin.Sheet(size: CGSize(width: 1000, height: 700), middle: 400)

    override func setUp() async throws {
        defaults.removePersistentDomain(forName: "StylusMarginTests")
    }

    private func made(stays: TimeInterval = 60) -> StylusMargin {
        let margin = StylusMargin(defaults: defaults, stays: stays)
        margin.lies(on: sheet)
        return margin
    }

    func testItComesWithAStepAndGoesWithTheSoundThePageAndTime() async throws {
        let margin = made()
        XCTAssertFalse(margin.shows)
        await margin.show()
        XCTAssertTrue(margin.shows)
        margin.hide()
        XCTAssertFalse(margin.shows, "the sound starts")
        await margin.show()
        await margin.pageTurned()
        XCTAssertFalse(margin.shows, "another page")
        let brief = made(stays: 0.05)
        await brief.show()
        for _ in 0..<100 where brief.shows { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertFalse(brief.shows, "the kit's time is over")
    }

    func testTheSheetsWayToAStepIsNoTurnOfThePage() async {
        let margin = made()
        await margin.show()
        margin.sheetGoes()
        await margin.pageTurned()
        XCTAssertTrue(margin.shows)
        margin.writes(leaning: 0)
        await margin.pageTurned()
        XCTAssertFalse(margin.shows, "once the stylus wrote again it is")
    }

    /// «Рука» of «Настройки» wins over the lean of the stylus (#1303).
    func testTheHandChosenWinsOverTheLean() async {
        let margin = made()
        WritingHand.left.choose(in: defaults)
        XCTAssertTrue(margin.leftHand)
        await margin.place()
        XCTAssertTrue(margin.onRight)
        margin.writes(leaning: 0.5)
        XCTAssertTrue(margin.leftHand)
        WritingHand.byLean.choose(in: defaults)
        XCTAssertFalse(margin.leftHand, "the stylus tells again")
        XCTAssertEqual(StylusMargin(defaults: defaults).leftHand, false)
    }

    func testItStandsOppositeTheHandAndNeverMovesWhileItShows() async {
        let margin = made()
        margin.writes(leaning: 0.5)
        await margin.show()
        XCTAssertFalse(margin.onRight, "a right hand")
        XCTAssertEqual(margin.place(0, on: sheet), CGPoint(x: PolkaStylusMeasure.backEdge, y: 400))
        margin.writes(leaning: -0.5)
        await margin.show()
        XCTAssertFalse(margin.onRight, "it shows: it stays")
        margin.hide()
        await margin.show()
        XCTAssertTrue(margin.onRight)
        XCTAssertEqual(margin.place(-1, on: sheet), CGPoint(x: 1000 - PolkaStylusMeasure.backEdge, y: 400 - PolkaStylusMeasure.backStep))
        margin.writes(leaning: 0.02)
        margin.hide()
        await margin.show()
        XCTAssertTrue(margin.onRight, "held upright it tells no hand")
        XCTAssertTrue(StylusMargin(defaults: defaults).onRight, "kept on the iPad")
    }

    func testItStandsAboveOrBelowASignOnTheMarginAndInsideTheSheet() async {
        let margin = made()
        margin.clear = { $0.count - 1 }
        await margin.show()
        XCTAssertEqual(margin.shift, 2 * PolkaStylusMeasure.backStep)
        margin.hide()
        margin.clear = { _ in 0 }
        await margin.show()
        XCTAssertEqual(margin.shift, 0)
        let low = StylusMargin.Sheet(size: CGSize(width: 1000, height: 420), middle: 400)
        XCTAssertLessThanOrEqual(margin.place(1, on: low).y + PolkaSize.touchMin / 2, 420, "the eraser's sign is whole on a low sheet")
        var asked: [CGRect] = []
        margin.clear = { asked = $0; return 0 }
        margin.lies(on: low)
        await until(5) { !asked.isEmpty }
        XCTAssertEqual(asked.first?.maxY, 420, "the signs are looked for where the three stand")
        XCTAssertEqual(asked.first?.midY, margin.place(0, on: low).y)
    }
}
