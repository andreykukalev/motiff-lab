import UIKit
import XCTest

/// Andrei's acceptance test of a PDF without notes (#1132; canvas PS-09, PS-14, PS-16), as far as the simulator can walk
/// it, on a small PDF drawn by the app (`-ml-screens-pdf`, PdfSeed). Choosing the file in «Файлы» and the click itself stay
/// for the hand.
@MainActor
final class PolkaPdfUITests: XCTestCase {
    private static let title = "Этюд из файла"
    private static let pdf = ["-ml-screens-pdf", "5"]

    /// A PDF just added is on the screen, its title the file's name: its pages turn by the arrows and a swipe, an arrow
    /// at the first page says there is nothing before it, and turned upright the iPad shows one page whole.
    func testThePagesTurn() throws {
        try WorkedPiece.launched("pdf-turn", .light, of: self, Self.pdf) { walk in
            try pages(walk, "1-2", "the PDF added")
            try walk.need(walk.element(Self.title), "the file's name for a title")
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

    /// Left for the library, the app closed and opened again: the PDF opens where it was left, and once left again it is
    /// opened from its line in the library at the same pages.
    func testThePageLeftIsThePageOpened() throws {
        try WorkedPiece.launched("pdf-kept", .light, of: self, Self.pdf) { walk in
            try pages(walk, "1-2", "the PDF added")
            for shown in ["2-3", "3-4"] {
                try walk.press(walk.button("Вперёд"), "the arrow forward")
                try pages(walk, shown, "the arrow forward")
            }
            let line = walk.button(beginning: Self.title)
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.need(walk.element(id: "ml-library-sections"), "the library", timeout: 10)

            walk.launch([])
            try pages(walk, "3-4", "the app opened again")
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.press(walk.button(beginning: "Все пьесы"), "«Все пьесы»", timeout: 10)
            try walk.press(line, "the PDF in the library", timeout: 10)
            try pages(walk, "3-4", "the PDF opened from the library")
        }
    }

    /// The PDF's screen shows `pages` of its five, said by the probe and by the sheet's words for VoiceOver.
    private func pages(_ walk: Walk, _ pages: String, _ after: String) throws {
        try walk.until("pages \(pages) of 5 after \(after)", timeout: 20) { $0.screen == "pdf" && $0.ready && $0["page"] == pages && $0["of"] == "5" }
        let ends = pages.split(separator: "-")
        let spoken = ends[0] == ends[1] ? "Страница \(ends[0]) из 5" : "Страницы \(ends[0])–\(ends[1]) из 5"
        XCTAssertEqual(walk.element(id: "ml-pdf").value as? String, spoken, after)
    }
}
