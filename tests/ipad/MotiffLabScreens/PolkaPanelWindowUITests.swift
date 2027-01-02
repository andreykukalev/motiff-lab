import XCTest

/// A panel where the notes beside it would keep less than 90 mm of the glass, in half of the screen: a window over them
/// (IN-47; PolkaPiecePanelLayout), closed by its × or pulled down by its bar past a quarter of the screen, and let go sooner
/// back in its place. What opened it brings it back as it was. The same upright
/// on a mini, which the runner's one iPad cannot show at its density; which screens have a window is PolkaPanelLayoutTests'.
/// Which of the two is in front is told by who takes a touch: behind the notes the window stays in the tree, as the panels put
/// away do (SheetPaper).
@MainActor
final class PolkaPanelWindowUITests: XCTestCase {
    func testAToolLeftForTheNotesComesBack() throws {
        try WorkedPiece.journey("window", .half, of: self) { piece in
            let walk = piece.walk, screen = walk.app.windows.firstMatch.frame
            let notes = try walk.settled(walk.element(id: "ml-notes"), "the notes").frame
            XCTAssertEqual(walk.button("Библиотека").frame.width, 48, accuracy: 1, "the books without their word")
            try piece.next(WorkedPiece.second)
            try piece.tool("Помощь в чтении")
            // The window's own element is told as its × alone: its two sides are measured by the × and by a card.
            let close = walk.button("Закрыть панель"), card = walk.element(id: "ml-tools-reading")
            let window = try walk.settled(close, "the window's ×").frame
            XCTAssertLessThan(notes.maxX - window.maxX, 32, "to the notes' right side")
            XCTAssertLessThan(try walk.settled(card, "the tool's card").frame.minX - notes.minX, 32, "and from their left one: over the whole width")
            XCTAssertGreaterThanOrEqual(window.minY, walk.button("Библиотека").frame.maxY, "«Библиотека» stays in view over it")
            XCTAssertLessThan(window.maxX, screen.width * 0.7, "the app has half of the screen")
            walk.shot("window-1-tool")

            try walk.press(walk.button("Закрыть панель"), "the window's ×")
            XCTAssertEqual(walk.element(id: "ml-notes").frame, notes, "the notes as they were")
            try notesTake(6, in: WorkedPiece.second, walk)
            try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
            try walk.see("the tool left for the notes, at once") { piece.inPanel("Названия").exists }

            pull(from: notes.midX, window.midY, by: screen.height / 8, walk)
            XCTAssertEqual(try walk.settled(close, "the window let go too soon").frame, window, "back in its place")
            pull(from: window.midX, window.midY, by: screen.height / 8, walk)
            XCTAssertEqual(try walk.settled(close, "the window pulled by its ×").frame, window, "no press of it")
            pull(from: notes.midX, window.midY, by: screen.height / 2, walk)
            try notesTake(7, in: WorkedPiece.second, walk)
            try walk.press(walk.element(id: "ml-tools"), "«Инструменты» again")
            XCTAssertEqual(try walk.settled(close, "the window opened again").frame, window, "in its place")
            try piece.turn("Показывать в нотах", on: true)
            try walk.see("its card says that it acts") { card.value as? String == "действует" }
            try walk.need(walk.element(id: "ml-tools-panel"), "among the other tools' cards")
        }
    }

    func testAPhraseChosenLeavesTheWindowOpen() throws {
        try WorkedPiece.journey("window-phrases", .half, of: self) { piece in
            let walk = piece.walk
            try walk.openFromMore("phrases")
            try piece.pressInPanel("Выбрать фразу 4")
            try piece.chosen(WorkedPiece.themeAgain)
            walk.shot("window-2-phrase")
            try walk.press(walk.button("Закрыть панель"), "the window's ×, the window still there")
            try notesTake(16, in: WorkedPiece.themeAgain, walk)
        }
    }

    /// A finger draws the window down by its header, from `x` across the screen and `y` down it.
    private func pull(from x: CGFloat, _ y: CGFloat, by way: CGFloat, _ walk: Walk) {
        let bar = walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
        bar.press(forDuration: 0.05, thenDragTo: bar.withOffset(CGVector(dx: 0, dy: way)), withVelocity: .slow, thenHoldForDuration: 0.2)
        walk.pause(0.5)
    }

    /// The window is out of the way: a touch of bar `number` puts the cursor into it, and the place stays.
    private func notesTake(_ number: Int, in place: Range<Int>, _ walk: Walk) throws {
        let before = walk.probe()?.int("tick")
        try WorkedPiece.spot(of: number, at: 0.1, walk).tap()
        try walk.until("the cursor in the bar touched, the place as it was") { probe in
            probe.span("sel") == place && probe.int("tick") != before && (probe.int("tick") ?? 0) > place.lowerBound
        }
    }
}
