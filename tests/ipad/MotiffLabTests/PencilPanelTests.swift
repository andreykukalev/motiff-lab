import XCTest

@testable import MotiffLab

/// The pencil's panel and its layers (behavior.md, 4.11.9, «Слои»; canvas PS-05, BP-03): what a touch of the paper and the sign do, the
/// switch «Стилус сразу пишет», and the pencil unused.
@MainActor
final class PencilPanelTests: XCTestCase {
    private let defaults = UserDefaults(suiteName: "PencilPanelTests")!
    private let panels = PolkaPanelsAway()
    private var on = false
    /// The tool taken again by what the palm did, by the one that was on.
    private var tool = "pencil"

    override func setUp() async throws {
        defaults.removePersistentDomain(forName: "PencilPanelTests")
    }

    private func made(_ atOnce: StylusAtOnce? = nil, idleOff: TimeInterval = 60) -> PencilPanel {
        let panel = PencilPanel(atOnce: atOnce ?? StylusAtOnce(store: defaults), idleOff: idleOff)
        panel.follow(panels) { [weak self] in self?.on ?? false } turn: { [weak self, weak panel] now in
            let was = self?.on ?? false
            self?.on = now
            if now { self?.tool = "pencil" }
            panel?.taken(now, was: was)
        } again: { [weak self, weak panel] in
            let had = self?.tool
            return {
                let was = self?.on ?? false
                self?.on = true
                if let had { self?.tool = had }
                panel?.taken(true, was: was)
            }
        }
        return panel
    }

    func testThePaperTakesAllAwayAtOnceAndTheSignBringsThePencilsPanelAlone() {
        let panel = made()
        panel.turn(true)
        XCTAssertTrue(panel.shows, "the pencil comes with its panel")
        panel.paperTouched()
        XCTAssertTrue(panels.away && !panel.shows && on, "the sheet and the sign, and the pencil writes on")
        XCTAssertFalse(panel.stands, "a dot of the stylus stays from here")
        panel.paperTouched()
        XCTAssertTrue(panels.away && !panel.shows, "nothing to take away, and nothing comes back")
        panel.signPressed()
        XCTAssertTrue(panel.shows && panels.away, "it alone")
        panel.paperTouched()
        XCTAssertTrue(!panel.shows && panels.away && on)
        panel.signPressed()
        panel.signPressed()
        XCTAssertTrue(!panel.shows && on, "the sign closes it too")
        panel.turn(false)
        panel.paperTouched()
        XCTAssertFalse(panels.away, "the pencil off, the paper brings the panels back as ever")
    }

    func testThePanelsPutAwayInTheMenuTakeThePencilsWithThem() {
        let panel = made()
        panel.turn(true)
        panels.hide()
        XCTAssertFalse(panel.shows)
        panels.bringBack()
        XCTAssertFalse(panel.shows, "«Меню» and Escape bring only the rest")
    }

    func testAFingersTapOnTheMusicIsThePapersOnlyWhileThereIsSomethingToTakeAway() {
        let panel = made(), hand = StylusHand()
        XCTAssertFalse(panel.takesTap(beside: hand), "the pencil off: the cursor's")
        panel.turn(true)
        XCTAssertTrue(panel.takesTap(beside: hand))
        XCTAssertTrue(panels.away)
        XCTAssertFalse(panel.takesTap(beside: hand), "the cursor's again")
    }

    func testWhatThePalmTookAwayComesBackWithTheStylus() {
        var now: TimeInterval = 100
        let panel = made(), hand = StylusHand { now }
        panel.turn(true)
        panel.paperTouched(beside: hand)
        now += 0.1
        hand.stylus(down: true)
        XCTAssertTrue(panel.shows && !panels.away)
        panel.paperTouched(beside: hand)
        XCTAssertTrue(panel.shows && !panels.away, "nor does it do anything beside the stylus")
    }

    func testThePalmsTouchGivesBackTheToolThatWasOn() {
        let atOnce = StylusAtOnce(store: defaults)
        atOnce.on = true
        let panel = made(atOnce), hand = StylusHand()
        panel.turn(true)
        tool = "fill"
        panel.paperTouched(beside: hand)
        XCTAssertFalse(on)
        hand.stylus(down: true)
        XCTAssertTrue(on && panel.shows)
        XCTAssertEqual(tool, "fill", "not the one the pencil opens with")
    }

    func testThePanelGoesWithASheetThatClosesForWriting() {
        let panel = made()
        panel.turn(true)
        panel.sheetChanged()
        XCTAssertTrue(panel.open)
        on = false
        panel.sheetChanged()
        XCTAssertFalse(panel.open)
    }

    func testWithTheStylusWritingAtOncePanelClosedIsThePencilOff() async {
        let atOnce = StylusAtOnce(store: defaults)
        XCTAssertFalse(atOnce.on, "off at first")
        atOnce.on = true
        XCTAssertTrue(StylusAtOnce(store: defaults).on, "kept on the iPad")
        let panel = made(atOnce)
        panel.turn(true)
        panel.paperTouched()
        XCTAssertTrue(panels.away && !on, "the finger points again")
        panel.paperTouched()
        XCTAssertFalse(panels.away, "and its touch of the paper brings the panels back")
        panel.signPressed()
        XCTAssertTrue(panel.shows && on)
        atOnce.on = false
        panel.signPressed()
        XCTAssertTrue(on && !panel.shows)
        atOnce.on = true
        await until(5) { !self.on }
        XCTAssertFalse(on, "turned on over a closed panel")
    }

    func testThePencilUnusedGoesOffByItselfButNotWhileAStrokeGoesOnNorWithTheStylusWritingAtOnce() async throws {
        let panel = made(idleOff: 0.2)
        panel.turn(true)
        panel.writes()
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertTrue(on, "a stroke goes on")
        panel.used()
        await until(5) { !self.on }
        XCTAssertFalse(on || panel.open)

        let atOnce = StylusAtOnce(store: defaults)
        atOnce.on = true
        let other = made(atOnce, idleOff: 0.2)
        other.turn(true)
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertTrue(on)
    }
}
