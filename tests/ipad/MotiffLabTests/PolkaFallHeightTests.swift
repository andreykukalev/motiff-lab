import XCTest
@testable import MotiffLab

/// How high «Падающие ноты» stand (PolkaFallHeight; behavior.md, 4.4.9): two lines at each opening, the finger's height from then on, and how the notes go with it.
@MainActor
final class PolkaFallHeightTests: XCTestCase {
    /// The notes' page: its lines, and what it was asked.
    private final class Page: ScorePage {
        var asked: [String] = []
        /// A line 0.2 of the width high, two 0.4, so 0.352 at the smallest sheet.
        var sheet: [String: Any] = ["line": 0.2, "two": 0.4, "most": 0.352, "share": 0.88,
                                    "stops": [["room": 0.2, "share": 1], ["room": 0.352, "share": 0.88], ["room": 0.4, "share": 1]]]

        func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
            let on = (argument as? [String: Any])?["on"] as? Bool
            let stand = (argument as? [String: Any])?["stand"] as? Bool ?? false
            asked.append(command.rawValue + (on.map { " \($0)" } ?? "") + (stand ? " stand" : ""))
            return on == false ? nil : sheet
        }

        func post(_ command: PageCommand, _ argument: Any) {}
    }

    private let wide = CGSize(width: 1000, height: 700)
    private let tall = CGSize(width: 800, height: 1000)

    private func opened(_ room: CGSize, above: CGFloat = 0) async -> (page: Page, height: PolkaFallHeight) {
        let page = Page(), height = PolkaFallHeight(page: page)
        height.landscape = room.width > room.height
        height.stands(in: PolkaFallHeight.Room(size: room, above: above))
        await height.fit()
        return (page, height)
    }

    private func until(_ holds: () -> Bool) async {
        for _ in 0..<100 where !holds() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    /// It takes what two lines leave; lying, they may be as small as the sheet may, upright they fill the width and the panel is never under its least.
    func testItOpensOverTwoLines() async {
        let lying = await opened(wide).height
        XCTAssertEqual(lying.height(in: wide), 348)
        XCTAssertEqual(lying.limits(in: wide), 348...500)
        let upright = await opened(tall).height
        XCTAssertEqual(upright.height(in: tall), 680)
        XCTAssertEqual(upright.limits(in: tall), 300...840)
        let under = await opened(wide, above: 50).height
        XCTAssertEqual(under.height(in: wide), 298, "under a take's plaque the notes have less")
    }

    /// The finger changes the height from where it took the edge, no farther than the limits; the notes go with it, and let go it stays there.
    func testTheFingerLeadsItAndItStays() async throws {
        let (page, height) = await opened(wide)
        height.lead(by: -10)
        await until { height.held != nil }
        XCTAssertEqual(height.held?.height, 348, "no jump as it is taken")
        XCTAssertEqual(height.held?.notes, PolkaPageMove(scale: 1, move: .zero))
        height.lead(by: -162)
        XCTAssertEqual(height.held?.height, 500)
        XCTAssertEqual(height.held?.lowest, 348)
        let move = try XCTUnwrap(height.held?.notes)
        XCTAssertEqual(move.scale, 1 / 0.88, accuracy: 0.001, "one line is as wide as the screen")
        XCTAssertEqual(move.move.x, 500 * (1 - 1 / 0.88), accuracy: 0.1)
        height.lead(by: -400)
        XCTAssertEqual(height.held?.height, 500)
        height.letGo()
        XCTAssertNil(height.held)
        XCTAssertEqual(height.height(in: wide), 500)
        await until { page.asked.last == "fallHold false" }
        XCTAssertEqual(page.asked, ["fallLines", "fallHold true", "fallHold false"])
    }

    /// An arrow changes it by its step; two touches, the next opening and the iPad turned bring the two lines back.
    func testTwoLinesComeBack() async {
        let (_, height) = await opened(wide)
        height.step(1)
        XCTAssertEqual(height.height(in: wide), 348 + PolkaLaneMeasure.heightStep)
        height.step(-1)
        height.step(-1)
        XCTAssertEqual(height.height(in: wide), 348, "never under the lowest")
        height.step(1)
        await height.fitAgain()
        XCTAssertEqual(height.height(in: wide), 348)
        height.step(1)
        height.landscape = false
        XCTAssertEqual(height.height(in: tall), 680)
    }

    /// Lines cut while the height is already theirs: the page stands them there itself. Another engraving keeps the finger's height.
    func testTheSameHeightStandsTheLinesAgain() async {
        let (page, height) = await opened(wide)
        await height.fitAgain()
        XCTAssertEqual(page.asked, ["fallLines", "fallLines", "fallHold false stand"])
        await height.fitAgain(keeps: true)
        XCTAssertEqual(page.asked.last, "fallHold false", "engraved anew, the notes stay where they were")
        height.step(1)
        await height.fitAgain(keeps: true)
        XCTAssertEqual(height.height(in: wide), 348 + PolkaLaneMeasure.heightStep)
        await height.fitAgain()
        XCTAssertEqual(page.asked.last, "fallLines", "another height lays the page out by itself")
    }

    /// The panel closed or the iPad turned under a finger: nothing of it is left for the next opening.
    func testAFingerDoesNotOutliveThePanel() async {
        let (page, height) = await opened(wide)
        height.lead(by: -10)
        await until { height.held != nil }
        height.lead(by: -60)
        height.goesAway(came: true)
        XCTAssertNil(height.held)
        XCTAssertFalse(height.led)
        await height.fit()
        XCTAssertEqual(height.height(in: wide), 348)
        height.lead(by: -10)
        await until { height.held != nil }
        height.landscape = false
        XCTAssertNil(height.held)
        XCTAssertFalse(height.led)
        height.goesAway(came: false)
        await until { page.asked.last == "fallHold false" }
        XCTAssertEqual(page.asked.last, "fallHold false", "what did not come is not waited for")
    }

    /// Before the page has told of its lines the panel is at its least height.
    func testWithoutNotesItIsAtItsLeast() {
        XCTAssertEqual(PolkaFallHeight(page: Page()).height(in: wide), PolkaLaneMeasure.panelLeast)
        XCTAssertNil(PolkaFallSheet(NSNull()))
    }
}
