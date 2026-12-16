import UIKit
import XCTest

/// The piece screen of the kit «Полка» (Workspace/PolkaPiece), launched on a library
/// cleared by the walk: Für Elise, the starter piece, opened from the library's first-launch page (PolkaLibraryUITests). In landscape and in portrait the frame is there (the
/// top bar's way back, the notes, the strip, the shelf's place and Play) and pictured; a double tap on the notes chooses
/// a bar and the place's block names it; with `-ml-polka-panel` a sample panel stands in its place (beside the notes in
/// landscape, under them in portrait with «Выше или ниже»), and a turn of the iPad keeps the place and the panel. With a
/// place, the shelf's items act once the sound has loaded (B-62 to B-65: «Повтор», the next stretch, «+ дальше», the tempo's
/// «Скорость»), «Ещё» offers how to read (B-102) and sight-reading shows only the notes until its label is held (B-27);
/// portrait and the dark theme are pictured when the pictures are asked for (SCREENS_DIR).
@MainActor
final class PolkaPieceUITests: XCTestCase {
    func testLandscape() throws { try frame(.landscapeLeft) }

    func testPortrait() throws { try frame(.portrait) }

    func testPanelInBothOrientations() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-piece-panel", dark: false, test: self)
        walk.launch(["-ml-screens-reset", "-ml-polka-panel"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        try walk.need(walk.button("Закрыть панель"), "the sample panel", timeout: 20)
        walk.shot("polka-piece-panel-land")
        XCUIDevice.shared.orientation = .portrait
        try walk.need(walk.button("Панель выше или ниже: перетащите край или коснитесь"), "«Выше или ниже» in portrait")
        XCTAssertTrue(walk.button("Закрыть панель").exists, "the panel stays open through a turn")
        walk.shot("polka-piece-panel-port")
        try walk.press(walk.button("Панель выше или ниже: перетащите край или коснитесь"), "«Выше или ниже»")
        walk.shot("polka-piece-panel-port-higher")
        try walk.press(walk.button("Закрыть панель"), "the panel's close")
        XCTAssertFalse(walk.button("Закрыть панель").exists, "the panel goes")
    }

    func testShelfAndReading() throws { try shelfAndReading(.landscapeLeft, dark: false) }

    func testShelfAndReadingPortrait() throws {
        try Walk.picturesAsked()
        try shelfAndReading(.portrait, dark: false)
    }

    func testShelfAndReadingDark() throws {
        try Walk.picturesAsked()
        try shelfAndReading(.landscapeLeft, dark: true)
        try shelfAndReading(.portrait, dark: true)
    }

    private func shelfAndReading(_ orientation: UIDeviceOrientation, dark: Bool) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let name = "polka-piece-shelf-" + (orientation.isLandscape ? "land" : "port") + (dark ? "-dark" : "")
        let walk = Walk(tag: name, dark: dark, test: self)
        walk.launch(["-ml-screens-reset"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        // The notes on their page before the double tap, as the screen's own journey waits (landscape above).
        try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
        try walk.need(walk.button("Слушать пьесу"), "Play with no place", timeout: 20)
        walk.app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).doubleTap()
        try walk.need(walk.button("Слушать место"), "Play of the place chosen", timeout: 6)
        // The place's items act once the sound has loaded.
        try walk.press(walk.button("Повтор, играть место по кругу"), "«Повтор» once the sound has loaded", timeout: 30)
        try walk.need(walk.button("±1 такт, слушать с тактом до и после"), "«±1 такт»")
        walk.shot(name)
        try walk.press(walk.button("Следующая фраза"), "the next stretch")
        try walk.press(walk.button("+ дальше, присоединить следующую фразу"), "«+ дальше»")
        walk.shot(name + "-joined")
        try walk.press(walk.tempo(), "the tempo's «Скорость»")
        try walk.need(walk.element("Ускоряться с каждым кругом"), "the ramp's switch")
        walk.shot(name + "-speed")
        try walk.press(walk.button("Закрыть панель"), "the panel's close")
        try walk.press(walk.button("Ещё: пьеса и настройки"), "«Ещё»")
        try walk.need(walk.button("Лентой"), "«Листать: лентой»")
        walk.shot(name + "-more")
        try walk.press(walk.button(beginning: "Игра с листа"), "«Игра с листа»")
        let cover = try walk.settled(walk.element("Игра с листа"), "the sight-reading cover")
        XCTAssertFalse(walk.button("Библиотека").exists, "only the notes show while sight-reading")
        walk.shot(name + "-sight")
        // Its label, held, leaves: the label stands at the cover's top, in the middle, the kit's `space.md` below its edge
        // and 44 points high (PolkaSightReading), one element with the cover for VoiceOver, so pressed where it stands.
        walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: cover.midX, dy: cover.minY + 12 + 22)).press(forDuration: 1.5)
        try walk.need(walk.button("Библиотека"), "the screen back after the label was held", timeout: 6)
        // «Сведения о пьесе» from «Ещё» (Andrei, 2026-12-16): the library's dialog over the piece, written by «Готово».
        try walk.press(walk.button("Ещё: пьеса и настройки"), "«Ещё» again")
        try walk.press(walk.button("Сведения о пьесе"), "«Сведения о пьесе» in «Ещё»")
        try walk.need(walk.element("Название"), "the piece's details over its screen")
        walk.shot(name + "-details")
        try walk.press(walk.button("Готово"), "«Готово» of the details")
        try walk.see("the details written and closed") { !walk.element("Название").exists }
        try walk.need(walk.button("Библиотека"), "the piece still on the screen")
    }

    private func frame(_ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let side = orientation.isLandscape ? "land" : "port"
        let walk = Walk(tag: "polka-piece-" + side, dark: false, test: self)
        walk.launch(["-ml-screens-reset"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        try walk.need(walk.button("Библиотека"), "the top bar's way back", timeout: 20)
        try walk.need(walk.element("Вся пьеса одной линией: где вы сейчас и где ваши пометки"), "the whole-piece strip")
        try walk.need(walk.element("Дважды коснитесь такта, чтобы выбрать место"), "the shelf's hint with no place")
        try walk.need(walk.button("Слушать пьесу"), "Play with no place")
        walk.shot("polka-piece-" + side)
        // On the first system of the first page, in both orientations.
        walk.app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).doubleTap()
        try walk.need(walk.button("Слушать место"), "Play of the place chosen by a double tap", timeout: 6)
        try walk.need(walk.button("Снять выделение"), "the place's clear")
        walk.shot("polka-piece-" + side + "-place")
        XCUIDevice.shared.orientation = orientation.isLandscape ? .portrait : .landscapeLeft
        try walk.need(walk.button("Слушать место"), "the place kept through a turn")
        walk.shot("polka-piece-" + side + "-turned")
    }
}
