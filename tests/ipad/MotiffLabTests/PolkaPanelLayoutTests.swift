import XCTest
@testable import MotiffLab

/// The panel's height in portrait (kit rules, «Панель в книжной, кнопка «Выше или ниже»»; PolkaPiecePanelLayout): normal
/// is `size.panel-portrait` (482, P-02); high leaves one system of notes, the one with the place, above it; «Выше или
/// ниже» goes between the two, and the choice, not a height, is what a turn of the iPad keeps.
final class PolkaPanelLayoutTests: XCTestCase {
    /// Portrait on the canvas's iPad: the screen less the top bar, the thin strip and the shelf's two rows there
    /// (PolkaShelfLayout).
    private let room = CGSize(width: PolkaSize.screenPortrait.width,
                              height: PolkaSize.screenPortrait.height - PolkaSize.topbar - PolkaSize.stripRest
                                  - PolkaSize.shelfPortrait)

    private func layout(_ chosen: PolkaPanelHeight, line: CGFloat? = nil) -> PolkaPiecePanelLayout {
        PolkaPiecePanelLayout(room: room, landscape: false, chosen: chosen, line: line)
    }

    func off_testTheNormalHeightIsTheKits() {
        XCTAssertEqual(layout(.normal).height, PolkaSize.panelPortrait)
        XCTAssertEqual(layout(.normal).notesInset.bottom, PolkaSize.panelPortrait)
    }

    func off_testHighLeavesTheSystemWithThePlaceAboveThePanel() {
        let system: CGFloat = 180
        XCTAssertEqual(layout(.high, line: system).height, room.height - system)
        XCTAssertEqual(room.height - layout(.high, line: system).notesInset.bottom, system, "the notes keep exactly the system")
    }

    func off_testHighIsTheNormalHeightUntilTheSystemIsReadAndNeverLower() {
        XCTAssertEqual(layout(.high).height, PolkaSize.panelPortrait)
        XCTAssertEqual(layout(.high, line: room.height - 100).height, PolkaSize.panelPortrait, "a system taller than half the room")
    }

    func off_testHigherOrLowerGoesBetweenTheTwo() {
        XCTAssertEqual(layout(.normal).toggled, .high)
        XCTAssertEqual(layout(.high, line: 180).toggled, .normal)
        XCTAssertEqual(layout(.dragged(PolkaSize.panelPortrait + 10), line: 180).toggled, .high, "dragged below the middle")
        XCTAssertEqual(layout(.dragged(room.height - 200), line: 180).toggled, .normal, "dragged above the middle")
    }

    func off_testADraggedHeightStaysWithinTheHeaderAndTheNotesLeast() {
        XCTAssertEqual(layout(.dragged(0)).height, PolkaSize.panelHeader + PolkaSize.panelContext)
        XCTAssertEqual(layout(.dragged(room.height * 2)).height, room.height - PolkaSize.panelHeader)
    }

    func off_testTheChoiceOutlivesATurn() {
        let wide = PolkaPiecePanelLayout(room: CGSize(width: room.height, height: room.width), landscape: true, chosen: .high, line: 180)
        XCTAssertEqual(wide.notesInset.trailing, PolkaSize.panelWidth, "beside the notes in landscape")
        XCTAssertEqual(PolkaPiecePanelLayout(room: room, landscape: false, chosen: wide.chosen, line: 180).height, room.height - 180)
    }
}
