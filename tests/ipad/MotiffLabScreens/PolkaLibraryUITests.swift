import UIKit
import XCTest

/// The library of «Полка» (Workspace/PolkaLibrary), launched on a library cleared by
/// the walk, and pictured: the first-launch page (B-99) and «Добавить пьесу» (B-26); Für Elise opened from it on the piece
/// screen and back by «Библиотека» to «Недавние» (B-12); two more of the pieces the app carries added from under «Все
/// пьесы» (B-58); the order by composer (B-60); one composer (B-59); a search that finds, its words marked, saved as a selection (B-59), and one
/// that finds nothing (B-143); «Выбрать» with a piece ticked, «Поставить тег» and the one confirmation of «Удалить…»;
/// «Все теги»; «Кратко» and back to «Подробно» (L2-06); and «Сведения о пьесе» (B-61) from a card's «⋯» (L2-05) with the
/// confirmation of «Удалить пьесу…». Landscape and light always; portrait (where «Разделы» opens the sections, P-05) and the dark theme as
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
        XCTAssertTrue(walk.button(beginning: "PDF").exists, "a PDF among them")
        XCTAssertFalse(walk.button(beginning: "Фото страниц").exists, "no photos of pages until notes are read from them")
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

        // A filter on is blue and says what it leaves; one word brings all the pieces back (B-59).
        try walk.press(walk.button("Композитор"), "the composers' list")
        try walk.press(walk.button(beginning: "Иоганн Себастьян Бах"), "Bach")
        try walk.need(walk.element("1 из 3."), "what is found")
        XCTAssertFalse(walk.button(beginning: "Менуэт").exists, "the filter narrows the list")
        walk.shot("library-filter")
        try walk.press(walk.button("Сбросить всё"), "«Сбросить всё»")
        try walk.need(walk.button(beginning: "Менуэт"), "all the pieces again")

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
        // The dialog's button says what it saves, as the one over the list that opened it: the dialog's is the lower one
        // (their order in the tree differs between landscape and portrait, run 51363182264).
        let save = walk.app.buttons.matching(NSPredicate(format: "label == %@", "Сохранить подборку")).allElementsBoundByIndex
        try walk.press(save.max { $0.frame.midY < $1.frame.midY } ?? walk.button("Сохранить подборку"), "«Сохранить подборку» of the dialog")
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
        try walk.need(walk.button(beginning: "Классика"), "the library's tags offered at once (brief 4.1.14)")
        try walk.need(walk.element("Выберите тег в списке или напишите новый."), "why «Поставить тег» waits")
        walk.shot("library-choose-tag")
        try walk.press(walk.button("Отмена"), "«Отмена»")
        try walk.press(walk.button("Удалить…"), "«Удалить…»")
        try walk.need(walk.element("Удалить пьесу?"), "the one confirmation")
        walk.shot("library-choose-delete")
        try walk.press(walk.button("Отмена"), "«Отмена»")
        try walk.press(walk.button("Закончить выбор"), "the end of the choosing")

        try section(walk, wide: wide, beginning: "Все теги")
        try walk.need(walk.button("Переименовать тег «Классика»"), "the tags with their rename")
        walk.shot("library-tags")
        try walk.press(walk.button("Закрыть"), "the close of «Все теги»")

        try section(walk, wide: wide, beginning: "Все пьесы")
        try cards(walk)
    }

    /// «Кратко» and a card's «⋯», in the list of all pieces.
    private func cards(_ walk: Walk) throws {
        // «Кратко»: one line a card, its button still named by title and composer (L2-06), kept until «Подробно».
        try walk.press(walk.button("Кратко"), "«Кратко»")
        try walk.need(walk.button(beginning: "Für Elise"), "Für Elise in the brief list")
        walk.shot("library-brief")
        try walk.press(walk.button("Подробно"), "«Подробно»")

        // The details from the card's «⋯».
        try walk.press(walk.button("«Für Elise»: сведения, плейлист, тег, удалить"), "«⋯» at Für Elise's card")
        try walk.press(walk.button("Сведения о пьесе"), "«Сведения о пьесе» in «⋯»")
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
        try walk.press(walk.button("Порядок"), "the order's list")
        try walk.press(walk.button(name), "«\(name)»")
    }

    /// «Очистить поиск», and the search empty after it (runs 49988486251, 49999581949, 50010874026: XCTest's hit test
    /// answered with the search's whole text field over the button, which is why `Walk.press` touches by place).
    private func clearSearch(_ walk: Walk) throws {
        let clear = walk.button("Очистить поиск")
        try walk.press(clear, "«Очистить поиск»")
        try walk.see("the search emptied by «Очистить поиск»") { !clear.exists }
    }
}
