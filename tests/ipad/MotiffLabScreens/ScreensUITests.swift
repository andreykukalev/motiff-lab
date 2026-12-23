import UIKit
import XCTest

/// The walk's journeys through the screens of «Полка» (version 2.0, stage 1) that cross them or turn the iPad, beside
/// what PolkaLibraryUITests (the library's sections, search, selections, «Выбрать», B-61) and PolkaPieceUITests (the
/// frame, the shelf, the speed's popover, «Ещё», sight-reading) walk already: a piece left and opened again where the
/// musician stopped (B-12, B-105); a turn of the iPad, there and back, that keeps the place chosen, the page in view and
/// the open speed's popover (kit rules, «Поворот»); the half page (B-103); the library's column of sections beside the list in landscape and
/// behind «Разделы» in portrait (P-05). Each asserts by the screens' accessibility ids (`ml-notes`, `ml-shelf`,
/// `ml-strip`, `ml-panel`, `ml-page`, `ml-library-sections`, `ml-library-list`) and the probe, and takes pictures when
/// they are asked for (SCREENS_DIR), in the dark theme as well. The iPad workflow's «Walk the screens» runs it with the
/// rest of the `Screens` scheme.
@MainActor
final class ScreensUITests: XCTestCase {
    /// A journey of the walk: its name (its pictures' and the baseline's), the baseline entries it protects (the draft of
    /// 2.0's, product/v20/stage1-ux-baseline-draft.md), where it starts and what it does.
    struct Journey {
        let name: String
        let protects: [String]
        var orientation = UIDeviceOrientation.landscapeLeft
        var arguments: [String] = []
        let run: @MainActor (ScreensUITests, Walk) throws -> Void
    }

    static let resume = Journey(name: "resume", protects: ["LIBR-02", "PLACE-06"], run: { try $0.resume($1) })
    static let goOn = Journey(name: "continue", protects: [], run: { try $0.goOn($1) })
    static let comeBack = Journey(name: "return", protects: [], run: { try $0.comeBack($1) })
    static let turn = Journey(name: "turn", protects: ["FRAME-02", "FRAME-03", "FRAME-04"], run: { try $0.turn($1) })
    static let half = Journey(name: "half-page", protects: ["READ-04", "VIEW-13"], orientation: .portrait,
                              arguments: [Walk.halfAhead, "<true/>"], run: { try $0.halfPage($1) })
    static let sections = Journey(name: "library-sections", protects: ["LIBR-01"], run: { try $0.sections($1) })

    func testResumeWhereLeft() throws { try walk(Self.resume) }

    func testResumeWhereLeftDark() throws {
        try Walk.picturesAsked()
        try walk(Self.resume, dark: true)
    }

    func testContinueFromTheLaunch() throws { try walk(Self.goOn) }

    func testReturnAfterAnotherPiece() throws { try walk(Self.comeBack) }

    func testTurnKeepsPlacePageAndPanel() throws { try walk(Self.turn) }

    func testTurnKeepsPlacePageAndPanelDark() throws {
        try Walk.picturesAsked()
        try walk(Self.turn, dark: true)
    }

    func testHalfPage() throws { try walk(Self.half) }

    func testHalfPageLandscape() throws {
        try Walk.picturesAsked()
        var landscape = Self.half
        landscape.orientation = .landscapeLeft
        try walk(landscape)
    }

    func testLibrarySections() throws { try walk(Self.sections) }

    func testLibrarySectionsDark() throws {
        try Walk.picturesAsked()
        try walk(Self.sections, dark: true)
    }

    // MARK: - Journeys

    /// A bar chosen on Für Elise, the library by «Библиотека» with the piece on «Недавние» and «Продолжить» (B-12); the
    /// piece opened again by it comes back with the same place, and the open strip says so (F-08) with «С начала пьесы»,
    /// which clears the place, and then «Вернуть прежнее», which brings it back (Andrei's answer 5 of 23.12).
    private func resume(_ walk: Walk) throws {
        try walk.openFurElise()
        try walk.need(walk.element(id: "ml-shelf"), "the shelf")
        try walk.need(walk.element(id: "ml-strip"), "the whole-piece strip")
        let place = try choosePlace(walk)
        try walk.press(walk.button("Библиотека"), "«Библиотека»")
        try walk.need(walk.element(id: "ml-library-sections"), "the library's column", timeout: 10)
        try walk.press(walk.button("Продолжить: Für Elise"), "«Продолжить» on «Недавние»", timeout: 10)
        try walk.need(walk.said("Как вы оставили"), "the open strip of the piece as it was left", timeout: 20)
        walk.shot("walk-resumed", settle: 0)
        try walk.until("the place back", timeout: 20) { $0.screen == "score" && $0.ready && $0.span("sel") == place }
        try walk.need(walk.button("Слушать место"), "Play of the place back")
        try walk.press(walk.button("С начала пьесы"), "«С начала пьесы»")
        try walk.until("no place") { $0.ready && $0.span("sel") == nil }
        try walk.press(walk.button("Вернуть прежнее"), "«Вернуть прежнее» in the strip")
        try walk.until("the place back again") { $0.ready && $0.span("sel") == place }
    }

    /// «Продолжить» (Andrei's scenario of 1.25): from the app's launch to the sound where the musician stopped in at most
    /// two touches, not from the piece's start and with nothing asked on the way. The app opens on the piece left, so it is
    /// one, Play.
    private func goOn(_ walk: Walk) throws {
        try walk.openFurElise()
        let place = try choosePlace(walk)
        try walk.press(walk.button("Библиотека"), "«Библиотека»")
        try walk.need(walk.button("Продолжить: Für Elise"), "the piece left, on «Недавние»", timeout: 10)
        // The piece's file is written as its screen goes, after the library shows.
        walk.pause(2)
        walk.launch([])
        try walk.until("the piece left, on the launch, with its place", timeout: 40) { $0.screen == "score" && $0.ready && $0.span("sel") == place }
        let play = try walk.need(walk.button("Слушать место"), "Play of the place", timeout: 20)
        try walk.see("Play ready with the sound", timeout: 30) { play.isEnabled }
        try walk.press(play, "Play, the one touch")
        try walk.until("the sound inside the place left") { probe in
            probe.on("playing") && place.map { $0.contains(probe.int("tick") ?? -1) } == true
        }
    }

    /// «Вернуться» (Andrei's scenario of 1.25): out to the library, another piece opened, and back: the place, the tempo, the
    /// hand and the repeat are as they were.
    private func comeBack(_ walk: Walk) throws {
        try walk.openFurElise()
        let place = try choosePlace(walk)
        let hand = try walk.need(walk.element(id: "ml-hand"), "the hand on the shelf")
        try walk.see("the hand ready with the sound", timeout: 30) { hand.isEnabled }
        try walk.press(hand, "the hand")
        try walk.need(walk.tempo(), "the shelf's tempo").coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        try walk.see("a step slower") { walk.tempo().value as? String == "95 %" }
        try walk.press(walk.button("Повтор, играть место по кругу"), "«Повтор», off")
        try walk.until("the repeat off") { !$0.on("loop") }

        try walk.press(walk.button("Библиотека"), "«Библиотека»")
        try walk.press(walk.button(beginning: "Все пьесы"), "«Все пьесы»", timeout: 10)
        try walk.press(walk.button(beginning: "Менуэт соль мажор"), "another piece", timeout: 10)
        try walk.until("the other piece, at its own pace and with no place", timeout: 30) { $0.screen == "score" && $0.ready && $0.span("sel") == nil }
        try walk.press(walk.button("Библиотека"), "«Библиотека» again", timeout: 10)
        try walk.press(walk.button(beginning: "Für Elise"), "the first piece again", timeout: 10)

        try walk.until("the place back, the repeat off", timeout: 30) { $0.ready && $0.span("sel") == place && !$0.on("loop") }
        try walk.see("the tempo back", timeout: 20) { walk.tempo().value as? String == "95 %" }
        try walk.see("the left hand back", timeout: 20) { walk.element(id: "ml-hand").label == "Руки: Левая. Сменить" }
    }

    /// A bar chosen, the next page turned to, the speed's popover opened; the iPad turned to portrait and back keeps all
    /// three. The popover is modal for VoiceOver, so XCTest sees only it while it is open: the place is read from the
    /// probe, and the page (the strip's first bar on the screen, `firstBar`) once the popover is closed (a touch outside),
    /// then it is opened again for the next turn.
    private func turn(_ walk: Walk) throws {
        try walk.openFurElise()
        let place = try choosePlace(walk)
        let strip = walk.element(id: "ml-strip")
        let first = strip.value as? String
        try walk.turnPage()
        try walk.see("the next page in view") { strip.value as? String != first }
        let page = firstBar(strip)
        let shown = strip.value as? String
        let ramp = walk.element("Ускорять по кругу")
        try walk.press(walk.tempo(), "the tempo's «Скорость»")
        try walk.need(ramp, "the speed's popover")
        walk.shot("walk-turn-land")
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            XCUIDevice.shared.orientation = orientation
            let side = orientation.isLandscape ? "landscape" : "portrait"
            try walk.see("the screen in \(side)") {
                let window = walk.app.windows.firstMatch.frame
                return (window.width > window.height) == orientation.isLandscape
            }
            try walk.need(ramp, "the speed's popover kept in \(side)")
            try walk.until("the place kept in \(side)") { $0.ready && $0.span("sel") == place }
            walk.shot("walk-turn-" + (orientation.isLandscape ? "back" : "port"))
            walk.outside()
            try walk.see("the popover closed by a touch outside") { !ramp.exists }
            do {
                try walk.see("the page kept in \(side)") { page != nil && firstBar(strip) == page }
            } catch {
                throw walk.miss("the page kept in \(side): «\(shown ?? "-")» before the turn, «\(strip.value as? String ?? "-")» after it")
            }
            try walk.until("the place kept by the touch outside") { $0.ready && $0.span("sel") == place }
            if !orientation.isLandscape {
                try walk.press(walk.tempo(), "the tempo's «Скорость» again")
                try walk.need(ramp, "the speed's popover again")
            }
        }
    }

    /// The half page ahead (B-103), on as the launch says it (`motiff.pageView.halfAhead`; its switch in «Ещё» is
    /// walked by PolkaPieceUITests), with a page whole chosen in «Ещё», «Размер», and read back as chosen (upright the
    /// notes open across the width, where «Следующая страница» first scrolls within the page): «Следующая страница» turns
    /// the view, first to half of the next page, with its notice and the pages in view «стр. 1 → 2», then to the next page
    /// whole. The pages are read from the notes' value, which says them whether the strip is open or thin.
    private func halfPage(_ walk: Walk) throws {
        try walk.openFurElise()
        try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
        let whole = walk.button("Целиком")
        try walk.press(whole, "«Размер: целиком» in «Ещё»")
        try walk.see("«Целиком» read as chosen") { whole.isSelected }
        walk.outside()
        try walk.see("«Ещё» closed") { !whole.exists }
        let notes = try walk.need(walk.element(id: "ml-notes"), "the notes", timeout: 10)
        func pages() -> String { notes.value as? String ?? "" }
        try walk.see("the pages in view said with the notes", timeout: 10) { !pages().isEmpty }
        let first = pages()
        try walk.turnPage()
        // Looked for at once: `need` waits a second before its first look, and the strip closes by its time.
        try walk.see("the pages in view in the open strip") { walk.element(id: "ml-page").exists }
        try walk.see("the view turned") { pages() != first }
        let frame = walk.app.windows.firstMatch.frame
        let side = frame.width > frame.height ? "land" : "port"
        guard pages().contains("→") else {
            // A page of one system, or one whose next page's top would show cut: it turns whole (page-turn.ts `aheadHalves`).
            walk.shot("walk-half-whole-" + side)
            return
        }
        try walk.need(walk.said("Половина перелистнута"), "the notice of the half turned")
        walk.shot("walk-half-" + side)
        let half = pages()
        try walk.turnPage()
        try walk.see("the next page whole") { pages() != half && !pages().contains("→") }
    }

    /// The library's column beside the list in landscape, with no «Разделы»; in portrait behind «Разделы» (P-05), closed
    /// again by the section chosen.
    private func sections(_ walk: Walk) throws {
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

    // MARK: - Helpers

    /// The first bar on the screen, the page in view's, from the strip's value («На экране такты 33–95 из 105»; before the
    /// beats are read «страница 2 из 4», its first page): what a turn of the iPad keeps. The value names every bar on the
    /// screen (#1051), so its last bar is not kept: landscape shows two pages side by side («Две рядом») where portrait
    /// shows one.
    private func firstBar(_ strip: XCUIElement) -> Int? {
        (strip.value as? String)?.split { !$0.isNumber }.first.flatMap { Int($0) }
    }

    /// A bar of the first system chosen by a double tap (the kit's gesture, PolkaPieceUITests' place); its span in ticks.
    private func choosePlace(_ walk: Walk) throws -> Range<Int>? {
        try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
        walk.app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).doubleTap()
        try walk.need(walk.button("Слушать место"), "Play of the place chosen", timeout: 6)
        return try walk.until("the place in the probe") { $0.span("sel") != nil }.span("sel")
    }

    /// The app launched in Russian on a cleared library, in the journey's orientation and the theme asked (its pictures
    /// tagged with both), and the journey walked; what the screen showed is kept when it fails.
    private func walk(_ journey: Journey, dark: Bool = false) throws {
        XCUIDevice.shared.orientation = journey.orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let side = journey.orientation.isLandscape ? "land" : "port"
        let walk = Walk(tag: journey.name + "-" + side + (dark ? "-dark" : ""), dark: dark, test: self)
        walk.launch(["-ml-screens-reset"] + journey.arguments)
        defer { walk.app.terminate() }
        do {
            try journey.run(self, walk)
        } catch {
            walk.failed(journey.name)
            throw error
        }
    }
}
