import UIKit
import XCTest

/// «Работа музыканта становится опорой» on the piece screen (brief 7.1 rule 19; kit rules, «Работа музыканта как
/// опора»), on Für Elise opened from a library cleared by the walk, with no place and no own phrases: what is missing
/// is said where it is missing, and the way to give it stands right there. A journey of its own, apart from the piece
/// screen's long one (PolkaPieceUITests), so neither waits on the other's steps.
@MainActor
final class PolkaMissingUITests: XCTestCase {
    func testNoPlaceAndNoOwnPhrasesSayItAndGiveTheWay() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-missing", dark: false, test: self)
        walk.launch(["-ml-screens-reset"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
        try walk.need(walk.button("Слушать пьесу"), "Play with no place", timeout: 20)
        // With no own phrases the arrow's notice is no dead end: it has «Поставить границу».
        try walk.press(walk.button("Следующая фраза. Своих фраз нет"), "the arrow to the next phrase, with no own phrases")
        try walk.need(walk.said("Своих фраз нет"), "the notice of the arrow")
        try walk.need(walk.button("Поставить границу"), "the notice's way to set a boundary")
        // With no place «Инструменты» says so and gives the way to choose one; the panel stays and comes alive.
        try walk.press(walk.element(id: "ml-tools"), "«Инструменты» with no place")
        try walk.need(walk.element(id: "ml-no-place"), "the line of what is missing, «Место не выбрано»")
        walk.shot("polka-missing-no-place")
        try walk.press(walk.button("Выбрать такт, где курсор"), "the way to choose the bar the cursor is in")
        try walk.need(walk.button("Слушать место"), "Play of the bar chosen from the panel", timeout: 6)
        XCTAssertTrue(walk.button("Закрыть панель").exists, "the panel stays open")
        try walk.see("the line gone once there is a place") { !walk.element(id: "ml-no-place").exists }
        walk.shot("polka-missing-place-chosen")
    }
}
