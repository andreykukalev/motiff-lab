import XCTest

@testable import MotiffLab

/// When a recording's whole strip is open (kit rules, «Лист на пюпитре»; brief 6.8.4 item 13; PolkaStripOpening): thin at rest, open by a
/// touch until a touch beside it, the kit's time, Play or a panel, and never while a panel is open.
@MainActor
final class PolkaStripOpeningTests: XCTestCase {
    func testOnlyATouchOpensItAndAllElseClosesIt() {
        XCTAssertTrue(PolkaStripOpening.after(.touch, panelOpen: false))
        XCTAssertFalse(PolkaStripOpening.after(.touch, panelOpen: true))
        for event in [PolkaStripOpening.Event.idle, .outside, .dismissed, .play, .panel] {
            XCTAssertFalse(PolkaStripOpening.after(event, panelOpen: false), "\(event)")
        }
    }

    func testATouchBesideClosesItAndAPanelKeepsItThin() {
        let model = PolkaStripModel()
        model.touchBegan(beside: false)
        XCTAssertFalse(model.isOpen, "the thin one opens by its own touch, not by one that began there")
        model.take(.touch)
        XCTAssertTrue(model.isOpen)
        model.touchBegan(beside: true)
        XCTAssertFalse(model.isOpen)
        model.take(.touch)
        model.panel(open: true)
        XCTAssertFalse(model.isOpen)
        model.take(.touch)
        XCTAssertFalse(model.isOpen)
    }
}
