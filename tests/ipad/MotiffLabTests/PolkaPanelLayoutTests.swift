import XCTest
@testable import MotiffLab

/// The panel's height in portrait (kit rules, «Панель в книжной, кнопка «Выше или ниже»»; PolkaPiecePanelLayout): normal
/// is `size.panel-portrait` (482, P-02); high leaves one system of notes, the one with the place, above it; «Выше или
/// ниже» goes between the two, and the choice, not a height, is what a turn of the iPad keeps.
final class PolkaPanelLayoutTests: XCTestCase {
    /// Portrait on the canvas's iPad: the screen less the top bar, the thin strip and the shelf as it is built there, the
    /// sides in a row over the centre's (PolkaShelfLayout; PolkaShelfTests: `reach` and `play`, 140).
    private let room = CGSize(width: PolkaSize.screenPortrait.width,
                              height: PolkaSize.screenPortrait.height - PolkaSize.topbar - PolkaSize.stripRest
                                  - PolkaSize.reach - PolkaSize.play)

    private func layout(_ chosen: PolkaPanelHeight, line: CGFloat? = nil) -> PolkaPiecePanelLayout {
        PolkaPiecePanelLayout(room: room, landscape: false, chosen: chosen, line: line)
    }

    func testTheNormalHeightIsTheKits() {
        XCTAssertEqual(layout(.normal).height, PolkaSize.panelPortrait)
        XCTAssertEqual(layout(.normal).notesInset.bottom, PolkaSize.panelPortrait)
    }

    func testHighLeavesTheSystemWithThePlaceAboveThePanel() {
        let system: CGFloat = 180
        XCTAssertEqual(layout(.high, line: system).height, room.height - system)
        XCTAssertEqual(room.height - layout(.high, line: system).notesInset.bottom, system, "the notes keep exactly the system")
    }

    func testHighIsTheNormalHeightUntilTheSystemIsReadAndNeverLower() {
        XCTAssertEqual(layout(.high).height, PolkaSize.panelPortrait)
        XCTAssertEqual(layout(.high, line: room.height - 100).height, PolkaSize.panelPortrait, "a system taller than half the room")
    }

    func testHigherOrLowerGoesBetweenTheTwo() {
        XCTAssertEqual(layout(.normal).toggled, .high)
        XCTAssertEqual(layout(.high, line: 180).toggled, .normal)
        XCTAssertEqual(layout(.dragged(PolkaSize.panelPortrait + 10), line: 180).toggled, .high, "dragged below the middle")
        XCTAssertEqual(layout(.dragged(room.height - 200), line: 180).toggled, .normal, "dragged above the middle")
    }

    func testADraggedHeightStaysWithinTheHeaderAndTheNotesLeast() {
        XCTAssertEqual(layout(.dragged(0)).height, PolkaSize.panelHeader + PolkaSize.panelContext)
        XCTAssertEqual(layout(.dragged(room.height * 2)).height, room.height - PolkaSize.panelHeader)
    }

    func testTheChoiceOutlivesATurn() {
        let wide = PolkaPiecePanelLayout(room: CGSize(width: room.height, height: room.width), landscape: true, chosen: .high, line: 180)
        XCTAssertEqual(wide.notesInset.trailing, PolkaSize.panelWidth, "beside the notes in landscape")
        XCTAssertEqual(PolkaPiecePanelLayout(room: room, landscape: false, chosen: wide.chosen, line: 180).height, room.height - 180)
    }
}
