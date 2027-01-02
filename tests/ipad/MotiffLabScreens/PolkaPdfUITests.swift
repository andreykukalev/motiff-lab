import UIKit
import XCTest

/// Andrei's acceptance test of a PDF without notes (#1132; canvas PS-09, PS-14, PS-16), as far as the simulator can walk
/// it, on a small PDF drawn by the app (`-ml-screens-pdf`, PdfSeed), and that of a piece with a PDF and notes (#1134,
/// PS-12; `-ml-screens-pdf-notes`). Choosing the file in «Файлы» and the click itself stay for the hand.
@MainActor
final class PolkaPdfUITests: XCTestCase {
    private static let title = "Этюд из файла"
    private static let pdf = ["-ml-screens-pdf", "5"]

    /// A PDF just added is on the screen, its title the file's name: its pages turn by the arrows and a swipe, the
    /// arrow back at the first page does nothing, and turned upright the iPad shows one page whole.
    func testThePagesTurn() throws {
        try WorkedPiece.launched("pdf-turn", .light, of: self, Self.pdf) { walk in
            try pages(walk, "1-2", "the PDF added")
            // By its start: a file's name comes with «й» as two signs, one letter for BEGINSWITH and not for `==`.
            try walk.need(walk.element(beginning: Self.title), "the file's name for a title")
            walk.shot("pdf-1-first")

            let forward = walk.button("Вперёд"), back = walk.button("Назад")
            XCTAssertEqual(try walk.need(forward, "the arrow forward").value as? String, "страница 3")
            try walk.press(forward, "the arrow forward")
            try pages(walk, "2-3", "the arrow forward")
            XCTAssertEqual(back.value as? String, "страница 1", "the arrows name the pages they bring")
            try walk.press(back, "the arrow back")
            try pages(walk, "1-2", "the arrow back")
            try walk.press(walk.button("Назад. Дальше некуда"), "the arrow back at the first page")
            try pages(walk, "1-2", "the arrow at the first page")

            walk.app.swipeLeft()
            try pages(walk, "2-3", "a swipe from right to left")
            XCUIDevice.shared.orientation = .portrait
            try pages(walk, "2-2", "the iPad upright")
            walk.shot("pdf-2-upright")
            try walk.press(forward, "the arrow forward, upright")
            try pages(walk, "3-3", "the arrow forward, upright")

            // «Инструменты» of a piece that is only a PDF (#1424): one works, the rest say what they need.
            try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
            try walk.need(walk.element(id: "ml-tools-panel"), "the tools beside the page")
            try walk.need(walk.element("У пьесы пока только PDF"), "what the piece lacks")
            XCTAssertTrue(walk.element(id: "ml-tools-takes").isEnabled, "«Записать себя» can act")
        }
    }

    /// «Ещё» of a PDF (canvas PD-06): one page on the screen in landscape, half a page ahead (PD-11), the page larger, the
    /// pages as one scroll, and upright still the page alone.
    func testHowThePagesShowIsChosen() throws {
        try WorkedPiece.launched("pdf-view", .light, of: self, Self.pdf) { walk in
            try pages(walk, "1-2", "the PDF added")
            let more = walk.button("Ещё: о пьесе, источники нот, настройки"), half = walk.app.switches["Полстраницы вперёд"]
            @MainActor func choose(_ what: String, _ act: @MainActor () throws -> Void) throws {
                try walk.press(more, "«Ещё»")
                try act()
                walk.shot("pdf-view-" + what)
                walk.app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()
                try walk.see("«Ещё» closed") { !half.exists && !walk.button("Лентой").exists }
            }
            try choose("1-more") {
                try walk.press(walk.button("Одна"), "«Страниц на экране: одна»")
                try walk.press(half, "«Полстраницы вперёд»")
                try walk.see("half a page ahead on") { half.value as? String == "1" }
            }
            try pages(walk, "1-1", "one page")
            let forward = walk.button("Вперёд")
            try walk.press(forward, "the arrow forward")
            try pages(walk, "1-2", "the next page's start")
            XCTAssertEqual([walk.button("Назад").value as? String, forward.value as? String], ["страница 1", "страница 2"])
            walk.shot("pdf-view-2-half")
            try walk.press(forward, "the arrow forward again")
            try pages(walk, "2-2", "page 2 whole")
            try choose("3-larger") {
                for _ in 0..<3 { try walk.press(walk.button("Размер страницы: больше"), "the page larger") }
            }
            try walk.press(forward, "the arrow forward, the page larger")
            try pages(walk, "3-3", "an enlarged page turns whole")
            walk.shot("pdf-view-4-larger")
            try choose("5-scroll") {
                try walk.press(walk.button("Лентой"), "«Листать: лентой»")
                try walk.press(walk.button("Две"), "«Страниц на экране: две»")
            }
            try pages(walk, "3-4", "the pages as one scroll")
            try walk.press(walk.button("Назад"), "the arrow back in the scroll")
            try pages(walk, "1-2", "the row before")
            XCUIDevice.shared.orientation = .portrait
            try pages(walk, "1-1", "upright, one page as it was chosen for that shape")
        }
    }

    /// A long PDF (canvas PD-07, PD-08): a finger led along the line of pages opens the ones under it as it is lifted, a
    /// touch of the shelf's middle all of them at once (PD-05), and at
    /// the last page the arrow forward leads nowhere.
    func testTheLineOfALongPdfOpensItsPages() throws {
        try WorkedPiece.launched("pdf-long", .light, of: self, ["-ml-screens-pdf", "48"]) { walk in
            try pages(walk, "1-2", "the PDF added", of: 48)
            let line = try walk.need(walk.element(id: "ml-pages-line"), "the line of pages")
            func point(_ across: CGFloat) -> XCUICoordinate { line.coordinate(withNormalizedOffset: CGVector(dx: across, dy: 0.5)) }
            // 24 at each side, 48 pages between: the middle of page 30.
            let width = line.frame.width, thirtieth = (24 + 29.5 * (width - 48) / 48) / width
            point(0.2).press(forDuration: 0.1, thenDragTo: point(thirtieth))
            try pages(walk, "30-31", "a finger led to page 30", of: 48)
            walk.shot("pdf-5-long")
            let middle = walk.element(id: "ml-pages")
            try walk.press(middle, "the shelf's middle")
            try walk.settled(walk.element(id: "ml-all-pages"), "all the pages")
            XCTAssertTrue(try walk.need(walk.button("страница 30"), "page 30 in the list").isSelected, "outlined, for it is open")
            walk.shot("pdf-8-all-pages")
            try walk.press(walk.button("страница 25"), "page 25")
            try pages(walk, "25-26", "a page of the list", of: 48)
            try walk.press(middle, "the shelf's middle again")
            try walk.press(walk.button("Закрыть панель"), "the list's close")
            try pages(walk, "25-26", "the list closed", of: 48)
            point(0.975).tap()
            try pages(walk, "47-48", "a touch at the line's end", of: 48)
            try walk.press(walk.button("Вперёд. Дальше некуда"), "the arrow forward at the last page")
            try pages(walk, "47-48", "the arrow at the last page", of: 48)
        }
    }

    /// The metronome clicks at the tempo set; a touch of a page leaves the pages alone on the screen while it goes on and
    /// they turn; another touch brings the panels back, and «Спрятать панели» of «Ещё» puts them away as the touch does.
    func testThePagesAloneWhileTheMetronomeClicks() throws {
        try WorkedPiece.launched("pdf-away", .light, of: self, Self.pdf) { walk in
            try pages(walk, "1-2", "the PDF added")
            let metronome = walk.element(id: "ml-metronome")
            try walk.press(metronome, "the metronome")
            let tempo = try walk.until("the metronome clicks") { $0.on("click") }.int("bpm") ?? 0
            walk.tempo().coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
            try walk.until("one beat a minute faster") { $0.int("bpm") == tempo + 1 }

            let paper = SheetPaper(walk: walk)
            let sheet = walk.element(id: "ml-pdf").frame
            let page = paper.point(sheet.width / 4, sheet.midY)
            try paper.hide(page)
            XCTAssertGreaterThan(walk.element(id: "ml-pdf").frame.height, sheet.height, "the pages take the panels' room")
            walk.shot("pdf-3-pages-alone")
            // The pages are still being laid out for the whole screen, and a swipe in that moment does not reach them.
            walk.pause(1)
            walk.app.swipeLeft()
            try pages(walk, "2-3", "a swipe with the panels away")
            try walk.until("the metronome goes on and the panels stay away") { $0.on("click") && $0["panels"] == "0" }
            try paper.show(page)
            try pages(walk, "2-3", "the panels back")
            try walk.until("the metronome goes on") { $0.on("click") && $0.int("bpm") == tempo + 1 }

            try walk.press(metronome, "the metronome again")
            try walk.until("the metronome off") { !$0.on("click") }
            try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
            try walk.press(walk.button("Спрятать панели"), "«Спрятать панели» in «Ещё»")
            try paper.gone("«Спрятать панели»")
            try paper.show(page)
        }
    }

    /// PD-12: the tempo's number opens «Метроном» beside the page, where the tempo is tapped and the count chosen without
    /// starting the click; the shelf shows the same tempo, and the panel's switch and the shelf's button are one.
    func testTheMetronomeOfAPdfIsSetWithoutNotes() throws {
        try WorkedPiece.launched("pdf-metronome", .light, of: self, Self.pdf) { walk in
            try pages(walk, "1-2", "the PDF added")
            try walk.press(walk.tempo(), "the tempo's number")
            let panel = walk.element(id: "ml-metronome-panel")
            try walk.need(panel, "«Метроном»")
            try pages(walk, "1-1", "beside the panel")
            let tap = walk.button(beginning: "Настучать темп")
            try walk.need(tap, "«Настучать темп»")
            // The simulator's touches are not quite even: touched on until three of them make a tempo.
            for _ in 0..<12 where tap.value as? String == "80" { tap.tap() }
            XCTAssertNotEqual(tap.value as? String, "80", "the tapped tempo")
            try walk.press(walk.button("Счёт на 3"), "«3»")
            XCTAssertTrue(walk.button("Счёт на 3").isSelected, "the count chosen")
            walk.shot("pdf-10-metronome")
            XCUIDevice.shared.orientation = .portrait
            try walk.settled(panel, "the panel beside the page")
            walk.shot("pdf-11-metronome-upright")
            XCUIDevice.shared.orientation = .landscapeLeft
            try walk.press(walk.button("Закрыть панель"), "the panel's close")
            try pages(walk, "1-2", "both pages back")
        }
    }

    /// PD-03: a piece whose PDF is not on this iPad says where the file is and asks for it; its pages cannot be turned and
    /// its metronome works. Choosing the file in «Файлы» stays for the hand.
    func testAPieceWhosePdfIsNotHereAsksForIt() throws {
        try WorkedPiece.launched("pdf-away", .light, of: self, ["-ml-screens-pdf-away", "5"]) { walk in
            try walk.press(walk.button(beginning: "Все пьесы"), "«Все пьесы»", timeout: 10)
            try walk.press(walk.button(beginning: Self.title), "the piece in the library", timeout: 10)
            try walk.need(walk.element("Этого PDF нет на этом iPad"), "what is told", timeout: 10)
            try walk.need(walk.button("Найти файл"), "«Найти файл»")
            try walk.need(walk.button("Вперёд. Дальше некуда"), "the arrow with no page")
            walk.shot("pdf-12-away")
            try walk.press(walk.tempo(), "the tempo's number")
            try walk.need(walk.element(id: "ml-metronome-panel"), "«Метроном»")
            try walk.press(walk.button("Закрыть панель"), "the panel's close")
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.need(walk.element(id: "ml-library-sections"), "the library", timeout: 10)
        }
    }

    /// Left for the library, the app closed and opened again: the PDF opens where it was left, and once left again it is
    /// opened from its line in the library at the same pages.
    func testThePageLeftIsThePageOpened() throws {
        try WorkedPiece.launched("pdf-kept", .light, of: self, Self.pdf) { walk in
            try pages(walk, "1-2", "the PDF added")
            for shown in ["2-3", "3-4"] {
                try walk.press(walk.button("Вперёд"), "the arrow forward")
                try pages(walk, shown, "the arrow forward")
            }
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.need(walk.element(id: "ml-library-sections"), "the library", timeout: 10)

            walk.launch([])
            try pages(walk, "3-4", "the app opened again")
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.press(walk.button(beginning: "Все пьесы"), "«Все пьесы»", timeout: 10)
            try walk.press(walk.button(beginning: Self.title), "the PDF in the library", timeout: 10)
            try pages(walk, "3-4", "the PDF opened from the library")
        }
    }

    /// #1134, #1385, #1386: the PDF's pages turned bring the notes to the bar they start with; two bars chosen and sounding
    /// there open the PDF at their page, where nothing sounds and nothing plays, and are chosen still as the notes come back.
    /// The title, the switch and what both shelves have stand where they were, and a held finger selects nothing.
    func testAPieceWithAPdfAndNotesShowsTheSamePlaceInBoth() throws {
        try WorkedPiece.launched("pdf-notes", .light, of: self, ["-ml-screens-pdf-notes", "5"]) { walk in
            try walk.openNotes("Пьеса с PDF")
            try WorkedPiece.soundReady(walk)
            let pdf = walk.element(id: "ml-source-pdf"), notes = walk.element(id: "ml-source-notes")
            let still = [walk.element(id: "ml-piece-title"), pdf, notes]
                + ["ml-metronome", "ml-metronome-settings", "ml-falling", "ml-tools", "ml-ask"].map { walk.element(id: $0) }
            // Where Play stands on the notes the PDF has an empty place, and a touch of it plays nothing.
            var play = CGRect.zero
            for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                XCUIDevice.shared.orientation = orientation
                try walk.settled(pdf, "«PDF | Ноты»")
                play = walk.button("Слушать пьесу").frame
                let stood = still.map(\.frame)
                try walk.press(pdf, "«PDF»")
                try walk.until("the PDF", timeout: 20) { $0.screen == "pdf" && $0.ready }
                XCTAssertEqual(still.map(\.frame), stood, "what both views have stands still")
                if orientation == .portrait {
                    try walk.press(notes, "«Ноты»")
                    try walk.until("the notes", timeout: 10) { $0.screen == "score" && $0.ready }
                }
            }
            try pages(walk, "1-2", "«PDF»")
            walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: play.midX, dy: play.midY)).tap()
            // The one word printed on the first page is its number, at its foot (PdfSeed).
            let sheet = walk.element(id: "ml-pdf").frame, number = CGVector(dx: sheet.midX - sheet.height * 595 / 842 / 2, dy: sheet.minY + sheet.height * 816 / 842)
            walk.app.coordinate(withNormalizedOffset: .zero).withOffset(number).press(forDuration: 2)
            walk.shot("pdf-held-finger")
            XCTAssertEqual(walk.app.menuItems.count, 0, "no menu of the system's")
            try SheetPaper(walk: walk).stay(away: false, after: "a held finger")
            try pages(walk, "1-2", "a held finger turns nothing")
            for shown in ["2-3", "3-4", "4-5"] {
                try walk.press(walk.button("Вперёд"), "the arrow forward")
                try pages(walk, shown, "the arrow forward")
            }
            walk.shot("pdf-4-with-notes")
            try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
            try walk.need(walk.element(id: "ml-tools-panel"), "the tools beside the page")
            try walk.press(walk.button("Закрыть панель"), "the tools' close")
            try walk.press(walk.tempo(), "the tempo's number")
            try pages(walk, "4-4", "the first of the two beside the panel")
            walk.shot("pdf-6-beside-a-panel")
            XCUIDevice.shared.orientation = .portrait
            try walk.settled(walk.element(id: "ml-metronome-panel"), "the panel beside the page")
            try pages(walk, "4-4", "the page beside the panel upright")
            walk.shot("pdf-7-beside-a-panel-upright")
            XCUIDevice.shared.orientation = .landscapeLeft
            try walk.press(walk.button("Закрыть панель"), "the panel's close")
            try pages(walk, "4-5", "both pages back")

            try walk.press(notes, "«Ноты»")
            try walk.until("the notes back, silent", timeout: 10) { $0.screen == "score" && $0.ready && !$0.on("playing") }
            let from = try WorkedPiece.spot(of: 64, at: 0.12, walk), to = try WorkedPiece.spot(of: 65, at: 0.9, walk)
            from.press(forDuration: 1, thenDragTo: to)
            let place = try walk.until("bars 64–65 the place") { $0.span("sel")?.count == 1440 }.span("sel")
            try walk.press(walk.button("Слушать место"), "Play")
            try walk.until("the place sounds") { $0.on("playing") }
            try walk.press(pdf, "«PDF» while it sounds")
            try pages(walk, "4-5", "«PDF» with bars 64–65 chosen")
            try walk.press(notes, "«Ноты» again")
            try walk.until("the same bars chosen, silent", timeout: 10) { $0.screen == "score" && $0.span("sel") == place && !$0.on("playing") }
            try walk.need(walk.button("Слушать место"), "Play is there again")
        }
    }

    /// «Игра с листа» of a PDF (canvas PD-14; #1187): only the pages, turned by a tap on a half of the screen, the slider
    /// left short of its end changes nothing, and slid to it brings the usual screen on the same pages.
    func testAPdfIsReadAtSight() throws {
        try WorkedPiece.launched("pdf-sight", .light, of: self, Self.pdf) { walk in
            try pages(walk, "1-2", "the PDF added")
            try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
            try walk.press(walk.button("Игра с листа"), "«Игра с листа»")
            let cover = walk.element("Игра с листа")
            // The bars under it stay in XCTest's tree, drawn nowhere and out of VoiceOver's reach (`polkaAway`).
            XCTAssertEqual(try walk.settled(cover, "the sight-reading cover").frame, walk.app.windows.firstMatch.frame, "it takes every touch of the screen")
            @MainActor func tap(_ dx: CGFloat, _ shown: String) throws {
                walk.app.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: 0.5)).tap()
                try walk.see(shown) { cover.value as? String == shown }
            }
            try tap(0.9, "Страницы 2–3 из 5")
            try tap(0.6, "Страницы 3–4 из 5")
            try tap(0.1, "Страницы 2–3 из 5")
            walk.shot("pdf-sight-1")
            try PieceControls(walk: walk).leaveSightReading()
            try pages(walk, "2-3", "sight-reading left")
        }
    }

    /// #1133 (canvas PD-15 to PD-17): the notes of a PDF a notation program drew are read on the iPad while its pages stay, are
    /// told as they come, and «Открыть ноты» shows them; the PDF stays beside them. How far the reading is shows for
    /// moments only, too short to be walked.
    func testTheNotesOfAPdfAreGot() throws {
        try WorkedPiece.launched("pdf-get-notes", .light, of: self, Self.engraved("fur-elise-a4")) { walk in
            try readNotes(walk, picture: "pdf-13-get-notes")
            try pages(walk, "1-2", "the notes read", of: 3)
            walk.shot("pdf-14-notes-ready")
            try walk.press(walk.button("Открыть ноты"), "«Открыть ноты»")
            try walk.until("the notes", timeout: 30) { $0.screen == "score" && $0.ready }
            walk.shot("pdf-15-notes-got")
            try WorkedPiece.soundReady(walk)
            try walk.press(walk.element(id: "ml-source-pdf"), "«PDF»")
            try pages(walk, "1-2", "«PDF» beside the notes", of: 3)
        }
    }

    /// PD-18: a PDF whose second page is a picture and whose third has a bar the reader is unsure of: the notes say both in
    /// their places. The button and the bar's number, which open the PDF there, lie on the page, out of a walk's reach.
    func testWhatTheReadingLeftInDoubtShowsInItsPlace() throws {
        try WorkedPiece.launched("pdf-doubts", .light, of: self, Self.engraved("fur-elise-doubts-a4")) { walk in
            try readNotes(walk)
            try walk.press(walk.button("Вперёд"), "the arrow forward")
            try pages(walk, "2-3", "the arrow forward", of: 3)
            try walk.press(walk.element(id: "ml-source-notes"), "«Ноты»")
            try walk.until("the notes", timeout: 30) { $0.screen == "score" && $0.ready }
            try walk.need(walk.said("перед ним страница 2 не прочитана"), "the page not read at the bar after it", timeout: 10)
            try walk.need(walk.said(" под вопросом"), "the bar in doubt")
            walk.shot("pdf-17-doubts")
        }
    }

    /// PD-19: pages the reader does not know as printed notes: why there are none and what can be done without them.
    func testAPdfWhoseNotesCannotBeReadSaysWhy() throws {
        try WorkedPiece.launched("pdf-no-notes", .light, of: self, Self.pdf) { walk in
            try pages(walk, "1-2", "the PDF added")
            try askForNotes(walk)
            try walk.need(walk.element("Что можно и так"), "what can be done without them", timeout: 30)
            XCTAssertFalse(walk.element(id: "ml-notes-read").exists)
            walk.shot("pdf-16-no-notes")
            try walk.press(walk.button("Закрыть панель"), "the panel's close")
            try pages(walk, "1-2", "both pages back")
        }
    }

    /// B-77: of a scan «Распознать» asks about sending it, says what goes and what is wanted first, and nothing goes by itself.
    func testAScanIsAskedAboutBeforeItIsSent() throws {
        try WorkedPiece.launched("pdf-scan", .light, of: self, ["-ml-screens-pdf-scan", "3"]) { walk in
            try pages(walk, "1-2", "the PDF added", of: 3)
            try walk.press(walk.element(id: "ml-source-notes"), "«Распознать»")
            try walk.need(walk.element(id: "ml-scan-send"), "«Отправить 3 страницы»", timeout: 30)
            try walk.need(walk.element(id: "ml-recognise-blocked"), "what it needs first")
            walk.shot("pdf-18-scan")
            try walk.press(walk.button("Отмена"), "«Отмена»")
            try pages(walk, "1-2", "nothing sent", of: 3)
        }
    }

    /// The launch with a PDF of music-core's own fixtures, engraved by a notation program.
    private static func engraved(_ name: String) -> [String] {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return ["-ml-screens-pdf-file", tests.appendingPathComponent("backend/Unit/MotiffLab.MusicCore.Tests/Import/Vector/Fixtures/\(name).pdf").path]
    }

    /// The notes of the PDF of three pages just added read, until they are told; `picture` names one of the panel that offers it.
    private func readNotes(_ walk: Walk, picture: String? = nil) throws {
        try pages(walk, "1-2", "the PDF added", of: 3)
        try askForNotes(walk)
        let read = walk.element(id: "ml-notes-read")
        try walk.settled(read, "«Прочитать ноты»", timeout: 30)
        if let picture { walk.shot(picture) }
        try walk.press(read, "«Прочитать ноты»")
        try walk.need(walk.said("Ноты готовы"), "that the notes are ready", timeout: 60)
    }

    private func askForNotes(_ walk: Walk) throws {
        try walk.press(walk.element(id: "ml-source-notes"), "«Распознать»")
        try walk.need(walk.element(id: "ml-notes-panel"), "its panel")
    }

    /// The PDF's screen shows `pages` of its `count`, said by the probe and by the sheet's words for VoiceOver.
    private func pages(_ walk: Walk, _ pages: String, _ after: String, of count: Int = 5) throws {
        try walk.until("pages \(pages) of \(count) after \(after)", timeout: 20) { $0.screen == "pdf" && $0.ready && $0["page"] == pages && $0["of"] == String(count) }
        let ends = pages.split(separator: "-")
        let spoken = ends[0] == ends[1] ? "Страница \(ends[0]) из \(count)" : "Страницы \(ends[0])–\(ends[1]) из \(count)"
        XCTAssertEqual(walk.element(id: "ml-pdf").value as? String, spoken, after)
    }
}
