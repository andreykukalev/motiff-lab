import XCTest

@testable import MotiffLab

/// When the whole-piece strip is open (kit rules, «Лист на пюпитре»; brief 6.8.4 item 13; Andrei's answers 6 of 21.12 and
/// 6 of 23.12; PolkaStripOpening): thin at rest, open by a touch until a touch beside it or the kit's time; opened
/// by the app (a jump from the strip, a label's walk, «Место не выбрано») it stays until a choice, Play or a touch beside
/// it; scrolling the cursor off the screen never opens it, and
/// neither does anything while a panel is open.
final class PolkaStripOpeningTests: XCTestCase {
    private func after(_ event: PolkaStripOpening.Event, from state: PolkaStripOpening? = nil, panelOpen: Bool = false) -> PolkaStripOpening? {
        PolkaStripOpening.after(event, from: state, panelOpen: panelOpen)
    }

    func testATouchOpensItAndTheTimeWithoutOneClosesIt() {
        XCTAssertEqual(after(.touch), .touched)
        XCTAssertEqual(after(.touch, from: .touched), .touched, "a touch of the open strip keeps it")
        XCTAssertNil(after(.idle, from: .touched))
        XCTAssertNil(after(.idle), "thin stays thin")
    }

    func testOpenedByTheAppItDoesNotCloseByTime() {
        XCTAssertEqual(after(.walked), .held(.walk))
        XCTAssertEqual(after(.noPlace, from: .touched), .held(.noPlace), "«Повтор» with no place, whatever had it open")
        for hold in [PolkaStripOpening.Hold.away, .walk, .noPlace] {
            XCTAssertEqual(after(.idle, from: .held(hold)), .held(hold))
        }
        XCTAssertEqual(after(.touch, from: .held(.noPlace)), .held(.noPlace), "a touch of it does not start the time")
    }

    func testPlayAChoiceAPanelOrVoiceOversCloseCloseItHoweverItOpened() {
        for state in [PolkaStripOpening.touched, .held(.walk), .held(.noPlace), .held(.away)] {
            for event in [PolkaStripOpening.Event.play, .chose, .panel, .dismissed, .outside] {
                XCTAssertNil(after(event, from: state), "\(event) from \(state)")
            }
        }
    }

    /// Andrei's answer 6: the cursor leaving the screen while the musician scrolls keeps the strip thin.
    func testTheCursorLeavingTheScreenNeverOpensIt() {
        XCTAssertNil(after(.cursor(away: true)))
        XCTAssertNil(after(.cursor(away: false)))
        XCTAssertNil(after(.jumped(cursorAway: true)), "a jump can only come from the open strip")
    }

    /// Brief 6.8.4 item 13: after a jump from the strip it stays open with «Вернуться к курсору» while the cursor is
    /// out of sight, and is an ordinary open strip again once the cursor shows.
    func testAJumpThatLeavesTheCursorOutOfSightHoldsItOpenUntilTheCursorShows() {
        XCTAssertEqual(after(.jumped(cursorAway: true), from: .touched), .held(.away))
        XCTAssertEqual(after(.jumped(cursorAway: false), from: .touched), .touched)
        XCTAssertEqual(after(.cursor(away: true), from: .touched), .held(.away), "the page turned under the open strip")
        XCTAssertEqual(after(.cursor(away: false), from: .held(.away)), .touched)
        XCTAssertEqual(after(.cursor(away: true), from: .held(.walk)), .held(.walk))
        XCTAssertEqual(after(.cursor(away: false), from: .held(.walk)), .held(.walk))
    }

    func testWithAPanelOpenItStaysThin() {
        XCTAssertNil(after(.touch, panelOpen: true))
        XCTAssertNil(after(.noPlace, panelOpen: true))
    }

    @MainActor
    func testTheModelFollowsTheRuleAndAPanelClosesIt() {
        let model = PolkaStripModel()
        XCTAssertFalse(model.isOpen)
        model.take(.noPlace)
        XCTAssertEqual(model.opening, .held(.noPlace))
        model.panel(open: true)
        XCTAssertFalse(model.isOpen)
        model.take(.touch)
        XCTAssertFalse(model.isOpen, "thin while the panel is open")
        model.panel(open: false)
        XCTAssertFalse(model.isOpen, "and after it")
        model.take(.touch)
        XCTAssertEqual(model.opening, .touched)
        model.take(.outside)
        XCTAssertNil(model.opening)
    }
}
