import UIKit
import XCTest

/// The piece screen of the kit «Полка» (Workspace/PolkaPiece, Debug builds only), launched with `-ml-polka` on a library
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
        walk.launch(["-ml-screens-reset", "-ml-polka", "-ml-polka-panel"])
        defer { walk.app.terminate() }
        try openFurElise(walk)
        try walk.need(walk.button("Закрыть панель"), "the sample panel", timeout: 20)
        try notesShown(walk)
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
        try picturesAsked()
        try shelfAndReading(.portrait, dark: false)
    }

    func testShelfAndReadingDark() throws {
        try picturesAsked()
        try shelfAndReading(.landscapeLeft, dark: true)
        try shelfAndReading(.portrait, dark: true)
    }

    private func picturesAsked() throws {
        guard let folder = ProcessInfo.processInfo.environment["SCREENS_DIR"], !folder.isEmpty else {
            throw XCTSkip("portrait and the dark theme are pictured when the pictures are asked for (SCREENS_DIR)")
        }
    }

    private func shelfAndReading(_ orientation: UIDeviceOrientation, dark: Bool) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let name = "polka-piece-shelf-" + (orientation.isLandscape ? "land" : "port") + (dark ? "-dark" : "")
        let walk = Walk(tag: name, dark: dark, test: self)
        walk.launch(["-ml-screens-reset", "-ml-polka"])
        defer { walk.app.terminate() }
        try openFurElise(walk)
        try notesShown(walk)
        walk.app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).doubleTap()
        try walk.need(walk.button("Слушать место"), "Play of the place chosen", timeout: 6)
        // The place's items act once the sound has loaded.
        try walk.press(walk.button("Повтор, играть место по кругу"), "«Повтор» once the sound has loaded", timeout: 30)
        try walk.need(walk.button("±1 такт, слушать с тактом до и после"), "«±1 такт»")
        walk.shot(name)
        try walk.press(walk.button("Следующая фраза"), "the next stretch")
        try walk.press(walk.button("+ дальше, присоединить следующую фразу"), "«+ дальше»")
        walk.shot(name + "-joined")
        try walk.press(walk.button("Открыть скорость"), "the tempo's «Скорость»")
        try walk.need(walk.element("Ускоряться с каждым кругом"), "the ramp's switch")
        walk.shot(name + "-speed")
        try walk.press(walk.button("Закрыть панель"), "the panel's close")
        try walk.press(walk.button("Ещё: пьеса и настройки"), "«Ещё»")
        try walk.need(walk.button("Лентой"), "«Листать: лентой»")
        walk.shot(name + "-more")
        try walk.press(walk.button(beginning: "Игра с листа"), "«Игра с листа»")
        try walk.need(walk.element("Игра с листа"), "the sight-reading cover")
        XCTAssertFalse(walk.button("Библиотека").exists, "only the notes show while sight-reading")
        walk.shot(name + "-sight")
        // Its label, held, leaves.
        walk.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.04)).press(forDuration: 1.5)
        try walk.need(walk.button("Библиотека"), "the screen back after the label was held", timeout: 6)
    }

    private func frame(_ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let side = orientation.isLandscape ? "land" : "port"
        let walk = Walk(tag: "polka-piece-" + side, dark: false, test: self)
        walk.launch(["-ml-screens-reset", "-ml-polka"])
        defer { walk.app.terminate() }
        try openFurElise(walk)
        try walk.need(walk.button("Библиотека"), "the top bar's way back", timeout: 20)
        try notesShown(walk)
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

    /// Für Elise from the empty library's first-launch page (B-99).
    private func openFurElise(_ walk: Walk) throws {
        try walk.press(walk.button(beginning: "Für Elise"), "Für Elise on the library's first-launch page", timeout: 20)
    }

    private func notesShown(_ walk: Walk) throws {
        try walk.need(walk.element("Ноты"), "the notes", timeout: 20)
    }
}
