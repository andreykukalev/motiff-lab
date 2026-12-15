import UIKit
import XCTest

/// The walk's journeys through the screens of «Полка» (version 2.0, stage 1) that cross them or turn the iPad, beside
/// what PolkaLibraryUITests (the library's sections, search, selections, «Выбрать», B-61) and PolkaPieceUITests (the
/// frame, the shelf, «Скорость», «Ещё», sight-reading) walk already: a piece left and opened again where the musician
/// stopped (B-12, B-105); a turn of the iPad, there and back, that keeps the place chosen, the page in view and the open
/// panel (kit rules, «Поворот»); the half page (B-103); the library's column of sections beside the list in landscape and
/// behind «Разделы» in portrait (P-05). Each asserts by the screens' accessibility ids (`ml-notes`, `ml-shelf`,
/// `ml-strip`, `ml-panel`, `ml-page`, `ml-library-sections`, `ml-library-list`) and the probe, and takes pictures when
/// they are asked for (SCREENS_DIR), in the dark theme as well. The iPad workflow's «Walk the screens» runs it with the
/// rest of the `Screens` scheme.
@MainActor
final class ScreensUITests: XCTestCase {
    func testResumeWhereLeft() throws { try resume(dark: false) }

    func testResumeWhereLeftDark() throws {
        try Walk.picturesAsked()
        try resume(dark: true)
    }

    func testTurnKeepsPlacePageAndPanel() throws { try turn(dark: false) }

    func testTurnKeepsPlacePageAndPanelDark() throws {
        try Walk.picturesAsked()
        try turn(dark: true)
    }

    func testHalfPage() throws { try halfPage(.portrait) }

    func testHalfPageLandscape() throws {
        try Walk.picturesAsked()
        try halfPage(.landscapeLeft)
    }

    func testLibrarySections() throws { try sections(dark: false) }

    func testLibrarySectionsDark() throws {
        try Walk.picturesAsked()
        try sections(dark: true)
    }

    // MARK: - Journeys

    /// A bar chosen on Für Elise, the library by «Библиотека» with the piece on «Недавние» and «Продолжить» (B-12); the
    /// piece opened again by it comes back with the same place and says so (B-105).
    private func resume(dark: Bool) throws {
        try journey("resume", .landscapeLeft, dark: dark) { walk in
            try walk.openFurElise()
            try walk.need(walk.element(id: "ml-shelf"), "the shelf")
            try walk.need(walk.element(id: "ml-strip"), "the whole-piece strip")
            let place = try choosePlace(walk)
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.need(walk.element(id: "ml-library-sections"), "the library's column", timeout: 10)
            try walk.press(walk.button("Продолжить: Für Elise"), "«Продолжить» on «Недавние»", timeout: 10)
            try walk.need(walk.said("Как вы оставили в прошлый раз"), "the notice of the visit resumed", timeout: 20)
            walk.shot("walk-resumed", settle: 0)
            try walk.until("the place back", timeout: 20) { $0.screen == "score" && $0.ready && $0.span("sel") == place }
            try walk.need(walk.button("Слушать место"), "Play of the place back")
        }
    }

    /// A bar chosen, the next page turned to, «Скорость» opened; the iPad turned to portrait and back keeps all three, the
    /// panel beside the notes in landscape and under them, with «Выше или ниже», in portrait.
    private func turn(dark: Bool) throws {
        try journey("turn", .landscapeLeft, dark: dark) { walk in
            try walk.openFurElise()
            let place = try choosePlace(walk)
            let strip = walk.element(id: "ml-strip")
            let first = strip.value as? String
            try walk.press(walk.button("Следующая страница"), "«Следующая страница»")
            try walk.see("the next page in view") { strip.value as? String != first }
            try walk.press(walk.button("Открыть скорость"), "the tempo's «Скорость»")
            try walk.need(walk.element(id: "ml-panel"), "the panel «Скорость»")
            // Read with the panel open: the notes it moves aside may show their pages two or one at a time.
            let page = strip.value as? String
            walk.shot("walk-turn-land")
            for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                XCUIDevice.shared.orientation = orientation
                let side = orientation.isLandscape ? "landscape" : "portrait"
                try walk.see("the screen in \(side)") {
                    let window = walk.app.windows.firstMatch.frame
                    return (window.width > window.height) == orientation.isLandscape
                }
                try walk.need(walk.element(id: "ml-panel"), "the panel kept in \(side)")
                XCTAssertEqual(walk.button("Панель выше или ниже: перетащите край или коснитесь").exists, !orientation.isLandscape,
                               "«Выше или ниже» only in portrait")
                try walk.until("the place kept in \(side)") { $0.ready && $0.span("sel") == place }
                try walk.see("the page kept in \(side)") { strip.value as? String == page }
                walk.shot("walk-turn-" + (orientation.isLandscape ? "back" : "port"))
            }
            try walk.press(walk.button("Закрыть панель"), "the panel's close")
            try walk.see("the panel gone") { !walk.element(id: "ml-panel").exists }
        }
    }

    /// The half page ahead (B-103, `motiff.pageView.halfAhead`, which no control of stage 1 offers yet): «Следующая
    /// страница» turns the view, first to half of the next page where one page shows whole, with its notice and the
    /// counter «стр. 1 → 2», then to the next page whole.
    private func halfPage(_ orientation: UIDeviceOrientation) throws {
        try journey("half", orientation, dark: false, arguments: ["-motiff.pageView.halfAhead", "<true/>"]) { walk in
            try walk.openFurElise()
            let counter = walk.element(id: "ml-page")
            try walk.need(counter, "the page counter", timeout: 10)
            let first = counter.label
            try walk.press(walk.button("Следующая страница"), "«Следующая страница»")
            try walk.see("the view turned") { counter.label != first }
            let side = orientation.isLandscape ? "land" : "port"
            guard counter.label.contains("→") else {
                // Two pages side by side, or a page taller than the screen: the page turns whole (page-turn.ts `aheadStep`).
                walk.shot("walk-half-whole-" + side)
                return
            }
            try walk.need(walk.said("Половина перелистнута"), "the notice of the half turned")
            walk.shot("walk-half-" + side)
            let half = counter.label
            try walk.press(walk.button("Следующая страница"), "«Следующая страница» again")
            try walk.see("the next page whole") { counter.label != half && !counter.label.contains("→") }
        }
    }

    /// The library's column beside the list in landscape, with no «Разделы»; in portrait behind «Разделы» (P-05), closed
    /// again by the section chosen.
    private func sections(dark: Bool) throws {
        try journey("sections", .landscapeLeft, dark: dark) { walk in
            try walk.openFurElise()
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            let column = walk.element(id: "ml-library-sections")
            try walk.need(column, "the library's column in landscape", timeout: 10)
            XCTAssertFalse(walk.button("Разделы").exists, "no «Разделы» beside the column")
            try walk.press(walk.button(beginning: "Все пьесы"), "«Все пьесы»")
            try walk.need(walk.element(id: "ml-library-list"), "the pieces")
            walk.shot("walk-sections-land")
            XCUIDevice.shared.orientation = .portrait
            try walk.see("the column behind «Разделы» in portrait") { !column.exists }
            try walk.need(walk.element(id: "ml-library-list"), "the pieces kept through the turn")
            try walk.press(walk.button("Разделы"), "«Разделы»")
            try walk.need(column, "the column over the list")
            walk.shot("walk-sections-port")
            try walk.press(walk.button(beginning: "Недавние"), "«Недавние» in the column")
            try walk.see("the column closed by the section chosen") { !column.exists }
            try walk.need(walk.button("Продолжить: Für Elise"), "«Недавние» with «Продолжить»")
        }
    }

    // MARK: - Helpers

    /// A bar of the first system chosen by a double tap (the kit's gesture, PolkaPieceUITests' place); its span in ticks.
    private func choosePlace(_ walk: Walk) throws -> Range<Int>? {
        try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
        walk.app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).doubleTap()
        try walk.need(walk.button("Слушать место"), "Play of the place chosen", timeout: 6)
        return try walk.until("the place in the probe") { $0.span("sel") != nil }.span("sel")
    }

    /// The app launched in Russian on a cleared library, in `orientation` and the theme asked, for the journey `name`
    /// (its pictures tagged with both); what the screen showed is kept when it fails.
    private func journey(_ name: String, _ orientation: UIDeviceOrientation, dark: Bool, arguments: [String] = [],
                         _ body: (Walk) throws -> Void) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: name + "-" + (orientation.isLandscape ? "land" : "port") + (dark ? "-dark" : ""), dark: dark, test: self)
        walk.launch(["-ml-screens-reset"] + arguments)
        defer { walk.app.terminate() }
        do {
            try body(walk)
        } catch {
            walk.failed(name)
            throw error
        }
    }
}
