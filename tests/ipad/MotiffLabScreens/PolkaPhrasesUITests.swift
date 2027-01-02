import UIKit
import XCTest

/// The musician's own phrases (kit rules, «Знак своей фразы», «Части фразы»; canvas F-02…F-12, PS-02…PS-04, B-17), on
/// «К Элизе» worked at (WorkedPiece): learnt phrase by phrase with the arrows, a difficult one by its parts, the parts
/// found in «Фразы» and set at the cursor, a phrase named in «Фразы», and the theme beside its return; the place's panel at
/// the piece's start and after it; and the first boundary set by the pencil on a piece just opened. Each step asserts by
/// the probe's place or what the screen names.
@MainActor
final class PolkaPhrasesUITests: XCTestCase {
    func testLearningByPhrasesAndParts() throws { try byPhrases(.light) }
    func testLearningByPhrasesAndPartsDark() throws { try byPhrases(.dark) }
    func testLearningByPhrasesAndPartsPortrait() throws { try byPhrases(.lightPortrait) }

    func testTheThemeBesideItsReturn() throws { try besideItsReturn(.light) }
    func testTheThemeBesideItsReturnDark() throws { try besideItsReturn(.dark) }

    func testThePlacesPanel() throws { try placePanel(.light) }
    func testThePlacesPanelDark() throws { try placePanel(.dark) }
    func testThePlacesPanelPortrait() throws { try placePanel(.lightPortrait) }

    func testTheWholePiece() throws { try whole(.light) }
    func testTheWholePieceDark() throws { try whole(.dark) }
    func testTheWholePiecePortrait() throws { try whole(.lightPortrait) }

    func testTheFirstBoundaryByThePencil() throws { try pencil(.light) }
    func testTheFirstBoundaryByThePencilDark() throws { try pencil(.dark) }
    func testTheFirstBoundaryByThePencilPortrait() throws { try pencil(.lightPortrait) }

    /// The theme, then the third phrase by its parts, then the second divided where the cursor stands.
    private func byPhrases(_ look: ScreensLook) throws {
        try WorkedPiece.journey("phrases", look, of: self) { piece in
            let walk = piece.walk
            walk.shot("phrases-1-opened")
            try piece.chooseTheme()
            try walk.need(walk.said("тема"), "the theme's own name on the shelf")
            walk.shot("phrases-2-theme")

            try piece.next(WorkedPiece.second)
            try piece.next(WorkedPiece.third)
            try walk.openFromMore("phrases")
            try piece.pressInPanel("Выбрать часть 3а")
            try piece.chosen(WorkedPiece.thirdFirstPart)
            try piece.closePanel()
            walk.shot("phrases-4-part")
            try piece.next(WorkedPiece.thirdSecondPart)
            walk.shot("phrases-5-next-part")

            // Back to the second phrase, whole, and the cursor led into it: with the pencil's tool of phrases the notes
            // offer to divide it there.
            try piece.previous(WorkedPiece.thirdFirstPart)
            try piece.previous(WorkedPiece.second)
            try WorkedPiece.spot(of: 6, at: 0.1, walk).tap()
            try walk.until("the cursor inside the phrase, the phrase still the place") { probe in
                probe.span("sel") == WorkedPiece.second && (probe.int("tick") ?? 0) > WorkedPiece.second.lowerBound
            }
            let controls = PieceControls(walk: walk), divide = walk.app.webViews.buttons["Разделить здесь"]
            XCTAssertFalse(divide.exists, "nothing to divide by without the pencil")
            try controls.takePencil()
            try walk.need(divide, "«Разделить здесь» at the cursor")
            walk.shot("phrases-6-divide")
            try walk.press(divide, "«Разделить здесь»")
            try walk.need(walk.said("Граница поставлена"), "the notice of the phrase divided")
            try walk.need(walk.said("Граница части после"), "the boundary between its two parts")
            walk.shot("phrases-7-divided", settle: 0)
            try controls.putPencilAway()

            try walk.openFromMore("phrases")
            try walk.need(piece.inPanel("Выбрать часть 2б"), "the new part's row")
            walk.shot("phrases-8-panel")
            try piece.pressInPanel("Выбрать фразу 4")
            try piece.chosen(WorkedPiece.themeAgain)
        }
    }

    /// A phrase named in «Фразы», then two of its rows side by side: the theme and its return, whose notes are the same.
    private func besideItsReturn(_ look: ScreensLook) throws {
        try WorkedPiece.journey("compare", look, of: self) { piece in
            let walk = piece.walk
            try walk.openFromMore("phrases")
            try piece.pressInPanel("Имя фразы 2")
            let field = walk.app.textFields["Имя"]
            try walk.press(field, "the name's field")
            field.typeText("ответ")
            walk.shot("compare-1-name")
            try walk.press(walk.button("Назвать"), "«Назвать»")
            try walk.need(piece.inPanel("Фраза 2, ответ"), "the phrase's row with its name")
            walk.shot("compare-2-named")

            try walk.press(walk.button("Две фразы или части рядом"), "«Две фразы или части рядом»")
            try piece.pressInPanel("Фраза 1")
            try piece.pressInPanel("Фраза 4")
            walk.shot("compare-3-marked")
            try walk.press(walk.button("Показать рядом 1 и 4"), "«Показать рядом 1 и 4»")
            try walk.need(walk.element(id: "ml-compare-line"), "what music-core says of the two", timeout: 10)
            walk.shot("compare-4-beside", settle: 2)
            try walk.press(walk.button(beginning: "Слушать: Фраза 4"), "Play of the theme's return", timeout: 30)
            try walk.until("the return sounds and is the place", timeout: 10) { $0.on("playing") && $0.span("sel") == WorkedPiece.themeAgain }
            try besideAlone(walk)
            try piece.pause()
            try walk.press(walk.button("Закрыть"), "the ×")
            try walk.see("the notes again") { !walk.element(id: "ml-compare-line").exists }
        }
    }

    /// П4 of milestone 01, steps 4 and 5: a touch of the margin leaves the two phrases with their names, the sound going on;
    /// the next brings everything back.
    private func besideAlone(_ walk: Walk) throws {
        let paper = SheetPaper(walk: walk), beside = walk.element(id: "ml-compare").frame
        let margin = paper.point(beside.minX + SheetPaper.edge, beside.midY)
        let play = try walk.need(walk.button(beginning: "Слушать: Фраза 1"), "the first phrase's Play").frame
        paper.point(beside.midX, play.maxY + 60).tap()
        try paper.stay(away: false, after: "a touch of its notes")
        try paper.hide(margin)
        try walk.until("the return sounds on") { $0.on("playing") && $0.span("sel") == WorkedPiece.themeAgain }
        walk.shot("compare-5-alone")
        // Where a Play was is paper: put away, it stays in the tree.
        try paper.show(paper.point(play.midX, play.midY))
        try walk.until("the return sounds on still") { $0.on("playing") && $0.span("sel") == WorkedPiece.themeAgain }
    }

    /// «Вся пьеса» from «Ещё» with the piece's phrases and place on it, the sound over it, its margin touched
    /// twice, a bar of its first line touched, and the way back.
    private func whole(_ look: ScreensLook) throws {
        try WorkedPiece.journey("whole", look, of: self) { piece in
            let walk = piece.walk, paper = SheetPaper(walk: walk)
            try piece.chooseTheme()
            try walk.openFromMore("whole")
            let whole = try walk.need(walk.element(id: "ml-whole-piece"), "the whole piece over the notes")
            try walk.need(walk.said("ваши фразы"), "what the marks mean", timeout: 10)
            walk.shot("whole-1-opened", settle: 2)
            try walk.press(walk.button("Слушать место"), "Play of the place")
            try walk.until("the place sounds", timeout: 10) { $0.on("playing") }
            walk.shot("whole-2-sounds", settle: 0)
            try piece.pause()
            let margin = paper.point(whole.frame.minX + SheetPaper.margin, whole.frame.midY)
            try paper.hide(margin)
            walk.shot("whole-3-alone")
            try paper.show(margin)
            // The first line lies a little under the top bar; past its clef, inside the first of the two columns or of the three.
            paper.point(whole.frame.minX + whole.frame.width * 0.3, whole.frame.minY + 70).tap()
            try walk.until("a bar is the place") { $0.span("sel").map { $0 != WorkedPiece.theme } == true }
            try walk.see("the notes again") { !whole.exists }
            walk.shot("whole-4-bar")
            try walk.openFromMore("whole")
            try walk.press(walk.button("Закрыть"), "the ×")
            try walk.see("the notes once more") { !whole.exists }
        }
    }

    /// The place's panel at the phrase that starts the piece, where no bar can sound before it, and at the one after,
    /// with the bar before it on; the place cleared, with the way back.
    private func placePanel(_ look: ScreensLook) throws {
        try WorkedPiece.journey("place", look, of: self) { piece in
            let walk = piece.walk
            try piece.chooseTheme()
            try walk.press(walk.element(id: "ml-place"), "the place's block")
            try walk.need(walk.element(id: "ml-place-panel"), "the place's panel")
            let lead = walk.app.switches["+1 перед местом"]
            XCTAssertFalse(lead.isEnabled, "the place starts the piece: no bar sounds before it")
            walk.shot("place-1-first-phrase")
            try piece.next(WorkedPiece.second)
            try walk.press(lead, "«+1 перед местом»")
            try walk.until("a bar sounds before the place, the place as it was") { probe in
                probe.span("sel") == WorkedPiece.second && (probe.span("sounds")?.lowerBound ?? .max) < WorkedPiece.second.lowerBound
            }
            walk.shot("place-2-bar-before")
            // On, the place itself says so, silent and sounding alike (NE-27).
            let says = { walk.element(id: "ml-place").label.contains("Включён «+1 перед местом»") }
            try walk.see("the bar before in the place in silence", says)
            try walk.press(walk.button("Слушать место"), "the sound with the bar before the place")
            try walk.see("the bar before in the place while it sounds", says)
            try piece.pause()
            XCTAssertTrue(says(), "it stays in silence")
            try walk.press(walk.element(id: "ml-place"), "the place's block again")
            try walk.see("the place's panel gone") { !walk.element(id: "ml-place-panel").exists }
            try walk.press(walk.button("Снять место"), "«Снять место»")
            try walk.need(walk.button(beginning: "Вернуться: "), "the way back to the place cleared")
            walk.shot("place-3-cleared", settle: 0)
            try walk.until("no place") { $0.span("sel") == nil }
            // Clearing the place leaves the musician's own marks (#1172).
            for phrase in 1...2 { try walk.need(PieceControls(walk: walk).number(ofPhrase: phrase), "phrase \(phrase) still on the sheet") }
        }
    }

    /// A piece with no phrases yet: the pencil taken, a boundary set by a touch in the fourth bar, where the theme's
    /// first phrase ends, the pencil put away and the phrase chosen by its number. The fingers' tool of the same pencil.
    private func pencil(_ look: ScreensLook) throws {
        try WorkedPiece.launched("pencil", look, of: self) { walk in
            try walk.openFurElise()
            try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
            try walk.need(walk.button("Слушать пьесу"), "Play with no place", timeout: 30)
            try walk.press(walk.element(id: "ml-pencil"), "the pencil")
            try walk.need(walk.element(id: "ml-pencil-capsule"), "its tools over the map")
            walk.shot("pencil-1-taken")
            try walk.press(walk.element(id: "ml-pencil-phrase"), "the phrases' tool")
            try WorkedPiece.spot(of: 4, at: 0.75, walk).tap()
            try walk.need(walk.element(beginning: "Граница фразы после такта 4"), "the boundary inside bar 4")
            walk.shot("pencil-2-boundary")
            try walk.press(walk.element(id: "ml-pencil-fingers"), "the fingers' tool")
            try walk.need(walk.element(id: "ml-fingers-row"), "the digits under the tools")
            walk.shot("pencil-3-fingers")
            try walk.press(walk.element(id: "ml-pencil-done"), "the pencil put away")
            try walk.need(PieceControls(walk: walk).number(ofPhrase: 1), "the phrase's number on the sheet")
            walk.shot("pencil-4-phrase")
        }
    }
}
