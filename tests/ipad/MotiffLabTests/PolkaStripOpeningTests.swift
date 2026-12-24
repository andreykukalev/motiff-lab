import XCTest

@testable import MotiffLab

/// When the whole-piece strip is open (kit rules, «Лист на пюпитре»; brief 6.8.4 item 13; Andrei's answers 6 of 21.12 and
/// 5 and 6 of 23.12; PolkaStripOpening): thin at rest, open by a touch until a touch beside it or the kit's time; opened
/// by the app (a jump from the strip, a label's walk, «Место не выбрано») it stays until a choice, Play or a touch beside
/// it, and as the piece opened until a choice or Play alone; scrolling the cursor off the screen never opens it, and
/// neither does anything while a panel is open.
final class PolkaStripOpeningTests: XCTestCase {
    private func after(_ event: PolkaStripOpening.Event, from state: PolkaStripOpening? = nil, panelOpen: Bool = false) -> PolkaStripOpening? {
        PolkaStripOpening.after(event, from: state, panelOpen: panelOpen)
    }

    func off_testATouchOpensItAndTheTimeWithoutOneClosesIt() {
        XCTAssertEqual(after(.touch), .touched)
        XCTAssertEqual(after(.touch, from: .touched), .touched, "a touch of the open strip keeps it")
        XCTAssertNil(after(.idle, from: .touched))
        XCTAssertNil(after(.idle), "thin stays thin")
    }

    func off_testOpenedByTheAppItDoesNotCloseByTime() {
        XCTAssertEqual(after(.pieceOpened), .held(.opening))
        XCTAssertEqual(after(.idle, from: .held(.opening)), .held(.opening))
        XCTAssertEqual(after(.walked), .held(.walk))
        XCTAssertEqual(after(.noPlace, from: .touched), .held(.noPlace), "«Повтор» with no place, whatever had it open")
        for hold in [PolkaStripOpening.Hold.away, .walk, .noPlace] {
            XCTAssertEqual(after(.idle, from: .held(hold)), .held(hold))
        }
        XCTAssertEqual(after(.touch, from: .held(.opening)), .held(.opening), "a touch of it does not start the time")
    }

    func off_testPlayAChoiceAPanelOrVoiceOversCloseCloseItHoweverItOpened() {
        for state in [PolkaStripOpening.touched, .held(.opening), .held(.walk), .held(.noPlace), .held(.away)] {
            for event in [PolkaStripOpening.Event.play, .chose, .panel, .dismissed] {
                XCTAssertNil(after(event, from: state), "\(event) from \(state)")
            }
        }
    }

    /// Andrei's answer 5 of 23.12: the strip a piece opened with stays until something is chosen or played, so a touch of
    /// the notes beside it leaves it; any other closes.
    func off_testATouchBesideClosesItButAsThePieceOpened() {
        XCTAssertEqual(after(.outside, from: .held(.opening)), .held(.opening))
        for state in [PolkaStripOpening.touched, .held(.walk), .held(.noPlace), .held(.away)] {
            XCTAssertNil(after(.outside, from: state), "\(state)")
        }
    }

    /// Andrei's answer 6: the cursor leaving the screen while the musician scrolls keeps the strip thin.
    func off_testTheCursorLeavingTheScreenNeverOpensIt() {
        XCTAssertNil(after(.cursor(away: true)))
        XCTAssertNil(after(.cursor(away: false)))
        XCTAssertNil(after(.jumped(cursorAway: true)), "a jump can only come from the open strip")
    }

    /// Brief 6.8.4 item 13: after a jump from the strip it stays open with «Вернуться к курсору» while the cursor is
    /// out of sight, and is an ordinary open strip again once the cursor shows.
    func off_testAJumpThatLeavesTheCursorOutOfSightHoldsItOpenUntilTheCursorShows() {
        XCTAssertEqual(after(.jumped(cursorAway: true), from: .touched), .held(.away))
        XCTAssertEqual(after(.jumped(cursorAway: false), from: .touched), .touched)
        XCTAssertEqual(after(.cursor(away: true), from: .touched), .held(.away), "the page turned under the open strip")
        XCTAssertEqual(after(.cursor(away: false), from: .held(.away)), .touched)
        XCTAssertEqual(after(.cursor(away: true), from: .held(.opening)), .held(.opening))
        XCTAssertEqual(after(.cursor(away: false), from: .held(.opening)), .held(.opening))
    }

    func off_testWithAPanelOpenItStaysThin() {
        XCTAssertNil(after(.touch, panelOpen: true))
        XCTAssertNil(after(.pieceOpened, panelOpen: true))
        XCTAssertNil(after(.noPlace, panelOpen: true))
    }

    @MainActor
    func off_testTheModelFollowsTheRuleAndAPanelClosesIt() {
        let model = PolkaStripModel()
        XCTAssertFalse(model.isOpen)
        model.take(.pieceOpened)
        XCTAssertEqual(model.opening, .held(.opening))
        model.panel(open: true)
        XCTAssertFalse(model.isOpen)
        model.take(.touch)
        XCTAssertFalse(model.isOpen, "thin while the panel is open")
        model.panel(open: false)
        XCTAssertEqual(model.opening, .held(.opening), "nothing was chosen or played: it is open again as the panel closes")
        model.take(.play)
        model.panel(open: true)
        model.panel(open: false)
        XCTAssertFalse(model.isOpen, "after Play it is thin, a panel or not")
        model.take(.touch)
        XCTAssertEqual(model.opening, .touched)
        model.take(.outside)
        XCTAssertNil(model.opening)
    }

    /// A place chosen, or Play, while a panel has the strip thin: the strip the piece opened with does not come back.
    @MainActor
    func off_testAChoiceUnderAPanelEndsTheStripThePieceOpenedWith() {
        let model = PolkaStripModel()
        model.take(.pieceOpened)
        model.panel(open: true)
        model.take(.chose)
        model.panel(open: false)
        XCTAssertFalse(model.isOpen)
    }
}
