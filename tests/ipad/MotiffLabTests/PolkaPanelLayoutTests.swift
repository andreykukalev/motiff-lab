import XCTest
@testable import MotiffLab

/// The panel's height in portrait (kit rules, «Панель в книжной, кнопка «Выше или ниже»»; PolkaPiecePanelLayout): normal
/// is `size.panel-portrait` (482, P-02), in a lower room half of it (E-polka-panel-6); high leaves one system of notes, the one with the place, above it; «Выше или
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

    func testTheNormalHeightIsTheKits() {
        XCTAssertEqual(layout(.normal).height, PolkaSize.panelPortrait)
        XCTAssertEqual(layout(.normal).notesInset.bottom, PolkaSize.panelPortrait)
    }

    /// The kit's 482 on the 834×1194 iPad with its own bars too (the status bar's 32, the home indicator's 20).
    func testTheKitsIPadKeepsTheKitsHeightUnderItsOwnBars() {
        let own = PolkaPiecePanelLayout(room: CGSize(width: room.width, height: room.height - PolkaPiecePanelLayout.ownBars), landscape: false)
        XCTAssertEqual(own.height, PolkaSize.panelPortrait)
    }

    /// Half and a third of the screen, a third with the largest text, a mini and a 10.2-inch iPad upright: the run of 1.26
    /// had 482 there, so 102 and 30 points of notes were left.
    func testInALowerRoomThePanelTakesNoMoreThanHalf() {
        for height in [584, 512, 404, 845, 812] as [CGFloat] {
            let low = PolkaPiecePanelLayout(room: CGSize(width: 590, height: height), landscape: false)
            XCTAssertEqual(low.height, height / 2, "\(height)")
            XCTAssertEqual(low.notesInset.bottom, height / 2, "\(height)")
        }
    }

    /// Between the kit's iPad and half, an iPad of 820×1180 with its own bars: the notes keep what they have on the kit's.
    func testInARoomALittleLowerTheNotesKeepTheirHeight() {
        let own = PolkaPiecePanelLayout(room: CGSize(width: 820, height: 892), landscape: false)
        XCTAssertEqual(own.height, 892 - PolkaPiecePanelLayout.notesPortrait)
        XCTAssertEqual(own.height, 468)
    }

    func testHigherOrLowerStillLeavesOneSystemInALowerRoom() {
        let low = PolkaPiecePanelLayout(room: CGSize(width: 590, height: 584), landscape: false, chosen: .high, line: 140)
        XCTAssertEqual(low.height, 584 - 140)
        XCTAssertEqual(low.toggled, .normal)
    }

    /// The system with the place comes above the normal panel only where it would not show whole there.
    func testTheNotesMoveOnlyForASystemThatWouldNotShowWhole() {
        let room = CGSize(width: 590, height: 584)
        func cuts(_ top: CGFloat, _ bottom: CGFloat, left: CGFloat = 0) -> Bool {
            PolkaPiecePlaceLineReader.cuts(CGRect(x: left, y: top, width: 590, height: bottom - top), room: room, notes: 292)
        }
        XCTAssertFalse(cuts(60, 200), "whole above the panel")
        XCTAssertTrue(cuts(200, 340), "its low notes under the panel")
        XCTAssertTrue(cuts(400, 540), "all of it under the panel")
        XCTAssertTrue(cuts(-10, 130), "cut at the view's top")
        XCTAssertFalse(cuts(700, 840), "scrolled out of the room by the musician")
        XCTAssertFalse(cuts(200, 340, left: 600), "on the page beside the view")
    }

    /// Names or a suggestion that come or go bring the system with the place back; a finger pinned or written does not
    /// scroll the notes from under the musician's hand (E-fingers-26).
    func testMarksMoveTheNotesOnlyAsTheyComeOrGo() {
        func room(_ suggestion: FingeringModel.Suggestion?, names: Int = 0, own: [FingerChange] = []) -> PolkaPiecePlaceLineReader.Room {
            let name = ReadingAnchorsAnswer.Anchor(noteId: "a", name: "соль¹", hand: "right", reasons: ["first"])
            let marks = PolkaPiecePlaceLineReader.Marks(names: Array(repeating: name, count: names), suggestion: suggestion, own: own)
            return PolkaPiecePlaceLineReader.Room(notes: 292, marks: marks)
        }
        let answer = FingeringAnswer(handSize: "medium", handsInferred: false, basis: "", handsNote: nil, strategies: [], differ: [],
                                     unfingered: [], ownPhrases: false)
        let suggested = FingeringModel.Suggestion(answer: answer, strategy: "", fixed: [:])
        var pinned = suggested
        pinned.fixed = ["a": 3]
        XCTAssertEqual(room(suggested), room(pinned))
        XCTAssertEqual(room(nil), room(nil, own: [FingerChange(setting: ["a": 3], from: [:])]))
        XCTAssertEqual(room(nil, names: 1), room(nil, names: 2))
        XCTAssertNotEqual(room(nil), room(suggested))
        XCTAssertNotEqual(room(nil), room(nil, names: 1))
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
