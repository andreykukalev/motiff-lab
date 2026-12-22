import UIKit
import XCTest

/// «Работа музыканта становится опорой» on the piece screen (brief 7.1 rule 19; kit rules, «Работа музыканта как
/// опора» and, in revision 108, «Стрелки на полке»), on Für Elise opened from a library cleared by the walk, with no
/// place and no own phrases: what is missing is said where it is missing, and the app puts in no stretch of its own,
/// so with no own phrase under the cursor there is no button. A journey of its own, apart from the piece
/// screen's long one (PolkaPieceUITests), so neither waits on the other's steps.
@MainActor
final class PolkaMissingUITests: XCTestCase {
    func testNoPlaceAndNoOwnPhrasesSayItAndPutInNoStretch() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-missing", dark: false, test: self)
        walk.launch(["-ml-screens-reset"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
        try walk.need(walk.button("Слушать пьесу"), "Play with no place", timeout: 20)
        // With no own phrases the arrow is dimmed and its touch says why, the words alone.
        try walk.press(walk.button("Следующая фраза. Своих фраз нет"), "the arrow to the next phrase, with no own phrases")
        try walk.need(walk.said("Своих фраз нет"), "the notice of the arrow")
        // With no place «Повтор» is dimmed and its touch says «Место не выбрано»; in no own phrase, no button.
        try walk.press(walk.button("Повтор места. Место не выбрано"), "«Повтор» with no place")
        try walk.need(walk.said("Место не выбрано"), "the notice of «Повтор»")
        walk.shot("polka-missing-repeat")
        // With no place «Инструменты» says so in its first line; the app offers no bar of its own choosing.
        try walk.press(walk.element(id: "ml-tools"), "«Инструменты» with no place")
        try walk.need(walk.element(id: "ml-no-place"), "the line of what is missing, «Место не выбрано»")
        XCTAssertFalse(walk.button("Выбрать такт, где курсор").exists, "no stretch put in by the app")
        XCTAssertTrue(walk.button("Слушать пьесу").exists, "still no place")
        walk.shot("polka-missing-no-place")
    }
}
