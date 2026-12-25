import XCTest

/// A panel where the notes beside it would keep less than 90 mm of the glass, in half of the screen: a window over them with
/// «К нотам» (canvas NE-24; PolkaPiecePanelLayout). Left by it, or by what shows something in the notes, the panel is
/// behind them and what opened it brings it back. The same upright on a mini, which the runner's one iPad cannot show at its
/// density; which screens have a window is PolkaPanelLayoutTests'.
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
            // Behind the notes it stays in the tree, as the panels put away do (SheetPaper): the notes take the touch.
            try walk.see("the window out of the way") { !back.isHittable }
            XCTAssertEqual(walk.element(id: "ml-notes").frame, notes, "the notes as they were")
            try WorkedPiece.spot(of: 6, at: 0.1, walk).tap()
            try walk.until("the cursor in the bar touched, the place as it was") { probe in
                probe.span("sel") == WorkedPiece.second && (probe.int("tick") ?? 0) > WorkedPiece.second.lowerBound
            }
            try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
            try walk.see("the tool left for the notes, at once") { back.isHittable && piece.inPanel("Объяснить знаки").exists }
        }
    }

    func testARowOfThePhrasesLeadsToTheNotes() throws {
        try WorkedPiece.journey("window-phrases", .half, of: self) { piece in
            let walk = piece.walk
            try walk.touchInStrip("Фразы")
            try piece.pressInPanel("Выбрать фразу 4")
            try walk.see("the window out of the way") { !walk.element(id: "ml-panel-back").isHittable }
            try piece.chosen(WorkedPiece.themeAgain)
            walk.shot("window-2-phrase")
        }
    }
}
