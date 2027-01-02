import UIKit
import XCTest

/// «Работа музыканта становится опорой» on the piece screen (brief 7.1 rule 19; kit rules, «Работа музыканта как
/// опора» and, in revision 108, «Стрелки на полке»), on Für Elise opened from a library cleared by the walk, with no
/// place and no own phrases: what is missing is said where it is missing, and «Повтор» points at the line with the
/// cursor in the shelf's dashed frame, whose touch takes it (behaviour 4.4.3; canvas PS-07). A journey of its
/// own, apart from the piece screen's long one (PolkaPieceUITests), so neither waits on the other's steps.
@MainActor
final class PolkaMissingUITests: XCTestCase {
    func testNoPlaceAndNoOwnPhrasesSayItAndOfferTheLineWithTheCursor() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-missing", dark: false, test: self)
        walk.launch(["-ml-screens-reset"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
        try walk.need(walk.button("Слушать пьесу"), "Play with no place", timeout: 20)
        // With no own phrases the arrows turn the pages (E-leaf-1).
        try walk.need(walk.button(beginning: "Вперёд"), "the arrow to the next page")
        // With no place «Инструменты» says so, and each card which line its tool takes, the one with the cursor (#1424); none waits for a place.
        try walk.press(walk.element(id: "ml-tools"), "«Инструменты» with no place")
        XCTAssertEqual(try walk.need(walk.element(id: "ml-tools-place"), "what is chosen").label, "Ничего не выбрано")
        let hide = walk.button("Спрятать ноты")
        try walk.see("the line «Спрятать ноты» takes") { (hide.value as? String)?.hasPrefix("строку") == true }
        XCTAssertTrue(hide.isEnabled, "«Спрятать ноты» can act")
        XCTAssertFalse(walk.button("Выбрать такт, где курсор").exists, "no stretch put in by the app")
        XCTAssertTrue(walk.button("Слушать пьесу").exists, "still no place")
        walk.shot("polka-missing-no-place")
        // With no place «Повтор» is dimmed and points at the line in the dashed frame, a panel open too; its touch makes it the place.
        try PieceControls(walk: walk).takePlaceOffered("Строка, где курсор", picture: "polka-missing-repeat")
        try walk.until("the line with the cursor chosen") { $0.ready && $0.span("sel") != nil }
    }
}
