import XCTest

/// A panel where the notes beside it would keep less than 90 mm of the glass, in half of the screen: a window over them with
/// «К нотам» (canvas NE-24; PolkaPiecePanelLayout). Left by it, or by what shows something in the notes, the panel is
/// behind them and what opened it brings it back. The same upright on a mini, which the runner's one iPad cannot show at its
/// density; which screens have a window is PolkaPanelLayoutTests'. Which of the two is in front is told by who takes a touch:
/// behind the notes the window stays in the tree, as the panels put away do (SheetPaper), and XCUITest calls its «К нотам» not
/// hittable in front too.
@MainActor
final class PolkaPanelWindowUITests: XCTestCase {
    func testAToolLeftForTheNotesComesBack() throws {
        try WorkedPiece.journey("window", .half, of: self) { piece in
            let walk = piece.walk, screen = walk.app.windows.firstMatch.frame
            let notes = try walk.settled(walk.element(id: "ml-notes"), "the notes").frame
            try piece.next(WorkedPiece.second)
            try piece.tool("Помощь в чтении")
            let back = walk.element(id: "ml-panel-back")
            try walk.need(back, "«К нотам»")
            XCTAssertFalse(walk.button("Закрыть панель").exists, "the way back in place of the ×")
            let window = try walk.settled(walk.element(id: "ml-panel"), "the window").frame
            XCTAssertEqual(window.width, notes.width, accuracy: 1, "over the whole width")
            XCTAssertLessThan(window.width, screen.width, "the app has half of the screen")
            walk.shot("window-1-tool")

            try walk.press(back, "«К нотам»")
            XCTAssertEqual(walk.element(id: "ml-notes").frame, notes, "the notes as they were")
            try notesTake(6, in: WorkedPiece.second, walk)
            try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
            try walk.see("the tool left for the notes, at once") { piece.inPanel("Объяснить знаки").exists }
            try piece.turn("Подписи опорных нот", on: true)
        }
    }

    func testARowOfThePhrasesLeadsToTheNotes() throws {
        try WorkedPiece.journey("window-phrases", .half, of: self) { piece in
            let walk = piece.walk
            try walk.touchInStrip("Фразы")
            try piece.pressInPanel("Выбрать фразу 4")
            try piece.chosen(WorkedPiece.themeAgain)
            walk.shot("window-2-phrase")
            try notesTake(16, in: WorkedPiece.themeAgain, walk)
        }
    }

    /// The window is out of the way: a touch of bar `number` puts the cursor into it, and the place stays.
    private func notesTake(_ number: Int, in place: Range<Int>, _ walk: Walk) throws {
        try WorkedPiece.spot(of: number, at: 0.1, walk).tap()
        try walk.until("the cursor in the bar touched, the place as it was") { probe in
            probe.span("sel") == place && (probe.int("tick") ?? 0) > place.lowerBound
        }
    }
}
