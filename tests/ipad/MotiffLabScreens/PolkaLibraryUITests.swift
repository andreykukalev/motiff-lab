import UIKit
import XCTest

/// The library of «Полка» (Workspace/PolkaLibrary), launched on a library cleared by
/// the walk, and pictured: the first-launch page (B-99) and «Добавить пьесу» (B-26); Für Elise opened from it on the piece
/// screen and back by «Библиотека» to «Недавние» (B-12); two more of the pieces the app carries added from under «Все
/// пьесы» (B-58); the order by composer (B-60); a search that finds, its words marked, saved as a selection (B-59), and one
/// that finds nothing (B-143); «Выбрать» with a piece ticked, «Поставить тег» and the one confirmation of «Удалить…»;
/// «Все теги»; and «Сведения о пьесе» (B-61) with the confirmation of «Удалить пьесу…». Landscape and light always; portrait (where «Разделы» opens the sections, P-05) and the dark theme as
/// well when the pictures are asked for (SCREENS_DIR), as the gallery does.
@MainActor
final class PolkaLibraryUITests: XCTestCase {
    func testLandscape() throws { try library(.landscapeLeft, dark: false) }

    func testPortrait() throws {
        try Walk.picturesAsked()
        try library(.portrait, dark: false)
    }

    func testLandscapeDark() throws {
        try Walk.picturesAsked()
        try library(.landscapeLeft, dark: true)
    }

    func testPortraitDark() throws {
        try Walk.picturesAsked()
        try library(.portrait, dark: true)
    }

    private func library(_ orientation: UIDeviceOrientation, dark: Bool) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let wide = orientation.isLandscape
        let walk = Walk(tag: "polka-library-" + (wide ? "land" : "port") + (dark ? "-dark" : ""), dark: dark, test: self)
        walk.launch(["-ml-screens-reset"])
        defer { walk.app.terminate() }

        try walk.need(walk.element("Пять пьес, чтобы начать"), "the first-launch page", timeout: 20)
        walk.shot("library-first")
        try walk.press(walk.button("Добавить пьесу"), "«Добавить пьесу»")
        try walk.need(walk.button(beginning: "Файл с нотами"), "the ways to add a piece")
        XCTAssertFalse(walk.button(beginning: "PDF").exists, "no PDF to add until the piece screen opens one (stage 7)")
        XCTAssertFalse(walk.button(beginning: "Фото страниц").exists, "no photos of pages until stage 7")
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
        if !wide { try walk.need(walk.button("Разделы"), "the portrait library keeps its shape while the search is typed") }
        walk.shot("library-search")
        try walk.press(walk.button("Сохранить подборку"), "«Сохранить подборку»")
        let name = walk.app.textFields["Название подборки"]
        try walk.need(name, "the selection's name")
        name.typeText("Бетховен")
        walk.shot("library-selection-name")
        try walk.press(walk.button("Сохранить"), "«Сохранить»")
        let named = walk.app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Бетховен")).firstMatch
        try walk.need(named, "the selection named over the list")
        walk.shot("library-selection")
        try clearSearch(walk)
        try walk.press(search, "the search")
        search.typeText("Карнавал")
        try walk.need(walk.element("По запросу «Карнавал» ничего не нашлось"), "nothing found")
        walk.shot("library-nothing")
        try clearSearch(walk)

        try walk.press(walk.button("Выбрать"), "«Выбрать»")
        try walk.press(walk.button(beginning: "Für Elise"), "Für Elise ticked")
        try walk.need(walk.element("Выбрано: 1"), "one piece chosen")
        walk.shot("library-choose")
        try walk.press(walk.button("Поставить тег"), "«Поставить тег»")
        walk.shot("library-choose-tag")
        try walk.press(walk.button("Отмена"), "«Отмена»")
        try walk.press(walk.button("Удалить…"), "«Удалить…»")
        try walk.need(walk.element("Удалить пьесу?"), "the one confirmation")
        walk.shot("library-choose-delete")
        try walk.press(walk.button("Отмена"), "«Отмена»")
        try walk.press(walk.button("Готово"), "the end of the choosing")

        try section(walk, wide: wide, beginning: "Все теги")
        try walk.need(walk.button("Переименовать тег «Классика»"), "the tags with their rename")
        walk.shot("library-tags")
        try walk.press(walk.button("Закрыть"), "the close of «Все теги»")

        // The details from the button at the row's end, in the list of all pieces.
        try section(walk, wide: wide, beginning: "Все пьесы")
        try walk.press(walk.button("Сведения о пьесе, Für Elise"), "«Сведения о пьесе» at Für Elise's row")
        try walk.need(walk.element("Название"), "the piece's details")
        walk.shot("library-details")
        try walk.press(walk.button("Удалить пьесу…"), "«Удалить пьесу…»")
        try walk.need(walk.element("Удалить пьесу?"), "the confirmation of the deleting")
        walk.shot("library-delete")
        try walk.press(walk.button("Отмена"), "«Отмена»: the piece stays")
        try walk.need(walk.button(beginning: "Für Elise"), "Für Elise still in the library")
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

    /// «Очистить поиск», touched at its place, and the search empty after it. In portrait, once a selection is saved,
    /// XCTest calls the button unpressable: its hit test answers with the search's text field, whose element spans the
    /// whole field, the button's place included, though nothing stands over the button and a touch there empties the
    /// search (runs 49988486251, 49999581949, 50010874026). So the touch goes by place and the test asks for its effect.
    private func clearSearch(_ walk: Walk) throws {
        let clear = walk.button("Очистить поиск")
        let place = try walk.need(clear, "«Очистить поиск»").frame
        walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: place.midX, dy: place.midY)).tap()
        try walk.see("the search emptied by «Очистить поиск»") { !clear.exists }
    }
}
