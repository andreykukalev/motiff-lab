import XCTest

/// The stack of pieces (behavior.md, part 11; canvas SP-01…SP-04) on a library cleared by the walk: three of the pieces the app
/// carries opened from it, two put on the stack by the sign at their rows; under the open piece's title the stack, «Недавние» and the
/// way of a piece between them, «•••» with the playlists, what a search finds, «Очистить» and the pieces brought back; in the library
/// «Стопка» with the same rows. Landscape and light always, portrait and dark when the pictures are asked for.
@MainActor
final class PolkaStackUITests: XCTestCase {
    func testTheStackUnderTheTitleAndInTheLibrary() throws { try stack(.light) }
    func testTheStackDark() throws { try stack(.dark) }

    private func stack(_ look: ScreensLook) throws {
        try WorkedPiece.launched("polka-stack", look, of: self) { walk in
            for title in ["Менуэт соль мажор", "Прелюдия до мажор", "Für Elise"] {
                // The first from the first-launch page, which has them all.
                let piece = walk.button(beginning: title)
                if !piece.waitForExistence(timeout: 5) { try walk.press(walk.button(beginning: "Классика"), "the section «Классика»") }
                try walk.press(piece, "«\(title)»", timeout: 10)
                try opened(walk, title)
                try walk.press(walk.button("Библиотека"), "the way back to the library", timeout: 30)
            }
            try walk.press(walk.button(beginning: "Недавние"), "«Недавние»")
            try walk.press(walk.button(beginning: "Добавить в стопку: Für Elise"), "the sign at Für Elise")
            try walk.press(walk.button(beginning: "Добавить в стопку: Менуэт"), "the sign at the minuet")
            walk.shot("stack-recent")
            try walk.press(row(walk, "Für Elise"), "Für Elise's row")
            try opened(walk, "Für Elise")
            try underTheTitle(walk)
            try walk.press(walk.button("Библиотека"), "the way back to the library", timeout: 10)
            try walk.press(walk.button(beginning: "Стопка"), "the section «Стопка»")
            try walk.need(walk.button(beginning: "Убрать из стопки: Für Elise"), "Für Elise in the section")
            XCTAssertFalse(walk.button(beginning: "Добавить в стопку").exists, "only what is on the stack")
            walk.shot("stack-section")
        }
    }

    private func underTheTitle(_ walk: Walk) throws {
        try walk.press(walk.element(id: "ml-piece-title"), "the piece's title", timeout: 30)
        try walk.need(walk.button(beginning: "Убрать из стопки: Менуэт"), "the minuet on the stack")
        try walk.need(walk.button(beginning: "Добавить в стопку: Прелюдия"), "the prelude in «Недавние»")
        XCTAssertFalse(walk.button("Играть с листа").exists, "no sight-reading at the stack")
        walk.shot("stack-list")

        try walk.press(walk.button(beginning: "Добавить в стопку: Прелюдия"), "the prelude's sign")
        try walk.need(walk.button(beginning: "Убрать из стопки: Прелюдия"), "the prelude on the stack")
        walk.shot("stack-list-all")

        try walk.press(walk.button("Плейлисты. Стопка"), "«•••»")
        try walk.need(walk.button("Сохранить плейлистом"), "what «•••» holds")
        walk.shot("stack-more")
        walk.outside(at: CGVector(dx: 0.95, dy: 0.9))
        try walk.see("«•••» closed") { !walk.button("Сохранить плейлистом").exists }

        try walk.press(walk.button("Очистить"), "«Очистить»")
        try walk.need(walk.element("В стопке пусто. Кнопка слева у пьесы кладёт её сюда."), "the empty stack")
        walk.shot("stack-empty")
        try walk.press(walk.button("Вернуть пьесы"), "«Вернуть пьесы»")
        try walk.need(walk.button(beginning: "Убрать из стопки: Прелюдия"), "the pieces brought back")

        let search = walk.app.textFields["Найти в библиотеке"]
        try walk.press(search, "the search")
        search.typeText("fur")
        try walk.need(walk.element("Найдено"), "what is found")
        try walk.need(walk.button(beginning: "Убрать из стопки: Прелюдия"), "the stack over what is found")
        walk.shot("stack-search")
        try walk.press(row(walk, "Für Elise"), "the open piece's row, which closes the list")
    }

    /// A piece's row, in the library or under the title. The title of a piece begins as its row does, and the tree has it while the
    /// piece's screen is hidden behind the library too.
    private func row(_ walk: Walk, _ title: String) -> XCUIElement {
        walk.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND NOT label ENDSWITH %@", title, "Другая пьеса")).firstMatch
    }

    /// The library gives way to the piece; what its screen has, one hidden behind the library has as well.
    private func opened(_ walk: Walk, _ title: String) throws {
        try walk.see("«\(title)» opened", timeout: 30) { !walk.button(beginning: "Классика").exists }
    }
}
