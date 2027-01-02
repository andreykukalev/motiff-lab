import XCTest

/// A place taken into a draft and tried there (canvas B-28 to B-33, B-46, B-50): the phrase «тема» taken from «Инструменты», its sheet over the notes, a
/// try changed by a pattern, its rhythm, «Новая проба» with the accompaniments, its notes changed by hand, and back to the notes.
@MainActor
final class PolkaDraftUITests: XCTestCase {
    func testAPlaceTriedInADraft() throws { try draft(.light) }
    func testAPlaceTriedInADraftDark() throws { try draft(.dark) }

    private func draft(_ look: ScreensLook) throws {
        try WorkedPiece.journey("draft", look, of: self) { piece in
            let walk = piece.walk
            try piece.chooseTheme()
            try piece.tool("Взять в черновик")
            let take = walk.element(id: "ml-draft-take")
            try walk.see("the draft can be made", timeout: 10) { take.exists && take.isEnabled }
            try WorkedPiece.show(take, walk)
            walk.shot("draft-1-take")
            walk.shot("draft-1b-button")
            try walk.need(take, "«Взять в черновик» at the foot").tap()
            crossing("there", walk)
            try walk.need(walk.element(id: "ml-draft-bar"), "the draft's sheet", timeout: 15)
            walk.shot("draft-2-sheet", settle: 2)

            let change = walk.element(id: "ml-draft-change")
            try walk.see("the try can be changed", timeout: 15) { change.exists && change.isEnabled }
            try walk.press(change, "«Изменить пробу»")
            try walk.press(walk.element(id: "ml-try-leftChords"), "«Левая рука аккордами»", timeout: 10)
            walk.shot("draft-3-change", settle: 2)
            try walk.press(walk.element(id: "ml-try-rhythm"), "«Ритм»")
            try walk.need(walk.element(id: "ml-try-rhythm-only"), "«Только ритм»")
            walk.shot("draft-4-rhythm")
            try piece.closePanel()

            try walk.press(walk.element(id: "ml-draft-new"), "«Новая проба»")
            try walk.need(walk.element(id: "ml-draft-styles"), "«Все рисунки»", timeout: 10)
            walk.shot("draft-5-new")
            try walk.press(walk.element(id: "ml-draft-styles"), "«Все рисунки»")
            try walk.need(walk.element(id: "ml-offer-put"), "«Положить пробой»", timeout: 10)
            walk.shot("draft-6-accompaniment", settle: 2)
            try piece.closePanel()

            try walk.press(change, "«Изменить пробу» again")
            try piece.pressInPanel("Править ноты руками")
            try walk.need(walk.element(id: "ml-try-notes"), "the lanes", timeout: 10)
            walk.shot("draft-7-by-hand", settle: 2)
            try walk.press(walk.element(id: "ml-draft-notes"), "the notes by hand closed")

            try walk.need(walk.button("Закрыть, вернуться к нотам"), "the ×").tap()
            crossing("back", walk)
            try walk.see("the notes again") { !walk.element(id: "ml-draft-bar").exists }
            try piece.chosen(WorkedPiece.theme)
            walk.shot("draft-8-notes", settle: 1)
        }
    }

    /// The place on its way from one view to the other, as often as pictures can be taken.
    private func crossing(_ way: String, _ walk: Walk) {
        for step in 1...5 { walk.shot("draft-crossing-\(way)-\(step)", settle: 0) }
    }
}
