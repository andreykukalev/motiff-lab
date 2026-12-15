import UIKit
import XCTest

/// The library of «Полка» (Workspace/PolkaLibrary, Debug builds only), launched with `-ml-polka` on a library cleared by
/// the walk, and pictured: the first-launch page (B-99) and «Добавить пьесу» (B-26); Für Elise opened from it on the piece
/// screen and back by «Библиотека» to «Недавние» (B-12); two more of the pieces the app carries added from under «Все
/// пьесы» (B-58); the order by composer (B-60); a search that finds and one that finds nothing (B-59, B-143); and «Сведения
/// о пьесе» (B-61). Landscape and light always; portrait (where «Разделы» opens the sections, P-05) and the dark theme as
/// well when the pictures are asked for (SCREENS_DIR), as the gallery does.
@MainActor
final class PolkaLibraryUITests: XCTestCase {
    func testLandscape() throws { try library(.landscapeLeft, dark: false) }

    func testPortrait() throws {
        try picturesAsked()
        try library(.portrait, dark: false)
    }

    func testLandscapeDark() throws {
        try picturesAsked()
        try library(.landscapeLeft, dark: true)
    }

    func testPortraitDark() throws {
        try picturesAsked()
        try library(.portrait, dark: true)
    }

    private func picturesAsked() throws {
        guard let folder = ProcessInfo.processInfo.environment["SCREENS_DIR"], !folder.isEmpty else {
            throw XCTSkip("portrait and the dark theme are pictured when the pictures are asked for (SCREENS_DIR)")
        }
    }

    private func library(_ orientation: UIDeviceOrientation, dark: Bool) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let wide = orientation.isLandscape
        let walk = Walk(tag: "polka-library-" + (wide ? "land" : "port") + (dark ? "-dark" : ""), dark: dark, test: self)
        walk.launch(["-ml-screens-reset", "-ml-polka"])
        defer { walk.app.terminate() }

        try walk.need(walk.element("Пять пьес, чтобы начать"), "the first-launch page", timeout: 20)
        walk.shot("library-first")
        try walk.press(walk.button("Добавить пьесу"), "«Добавить пьесу»")
        try walk.need(walk.button(beginning: "Файл с нотами"), "the ways to add a piece")
        walk.shot("library-add")
        try walk.press(walk.button("Закрыть"), "the close of «Добавить пьесу»")

        try open(walk, "Für Elise")
        try walk.need(walk.button("Продолжить: Für Elise"), "«Продолжить» with the piece opened", timeout: 10)
        walk.shot("library-recent")

        try section(walk, wide: wide, beginning: "Все пьесы")
        try open(walk, "Менуэт соль мажор")
        try section(walk, wide: wide, beginning: "Все пьесы")
        try open(walk, "Прелюдия до мажор")
        try section(walk, wide: wide, beginning: "Все пьесы")
        try walk.need(walk.button(beginning: "Прелюдия до мажор"), "the pieces added in the list")
        walk.shot("library-all")

        try order(walk, "По композитору")
        walk.shot("library-composer")
        try order(walk, "По названию")

        let search = walk.app.textFields["Название, композитор, тег"]
        try walk.press(search, "the search")
        search.typeText("fur")
        try walk.need(walk.button(beginning: "Für Elise"), "Für Elise found without its accent")
        XCTAssertFalse(walk.button(beginning: "Менуэт").exists, "the search narrows the list")
        walk.shot("library-search")
        try walk.press(walk.button("Очистить поиск"), "«Очистить поиск»")
        try walk.press(search, "the search")
        search.typeText("Карнавал")
        try walk.need(walk.element("По запросу «Карнавал» ничего не нашлось"), "nothing found")
        walk.shot("library-nothing")
        try walk.press(walk.button("Очистить поиск"), "«Очистить поиск»")

        let row = try walk.need(walk.button(beginning: "Für Elise"), "Für Elise's row")
        row.press(forDuration: 1)
        try walk.press(walk.button("Сведения о пьесе"), "«Сведения о пьесе» in the row's menu")
        try walk.need(walk.element("Название"), "the piece's details")
        walk.shot("library-details")
        try walk.press(walk.button("Готово"), "«Готово»")
    }

    /// A piece by the start of its title, opened on its screen, then the library again by «Библиотека».
    private func open(_ walk: Walk, _ title: String) throws {
        try walk.press(walk.button(beginning: title), "«\(title)»", timeout: 10)
        try walk.press(walk.button("Библиотека"), "the piece screen's way back", timeout: 30)
    }

    /// A section of the column, by the start of its name; in portrait from «Разделы».
    private func section(_ walk: Walk, wide: Bool, beginning name: String) throws {
        if !wide { try walk.press(walk.button("Разделы"), "«Разделы»") }
        try walk.press(walk.button(beginning: name), "the section «\(name)»")
    }

    /// The order of the pieces, from its list.
    private func order(_ walk: Walk, _ name: String) throws {
        try walk.press(walk.button("порядок"), "the order's list")
        try walk.press(walk.button(name), "«\(name)»")
    }
}
