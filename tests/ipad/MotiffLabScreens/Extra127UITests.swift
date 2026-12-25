import UIKit
import XCTest

/// Throwaway, for the one full run of build 1.27: what no journey pictures. A PDF in the dark theme and in every size of
/// the window, sight-reading over it, the library's top in every size with a long title, and the trace's explanation open.
@MainActor
final class Extra127UITests: XCTestCase {
    func testPdfDark() throws { try pdf("dark", .dark, turned: true) }
    func testPdfInHalf() throws { try pdf("half", .half, []) }
    func testPdfInAThird() throws { try pdf("third", .light, WindowPart.arguments(375, 820)) }
    func testPdfOnAMini() throws { try pdf("mini", .lightPortrait, WindowPart.arguments(744, 1133)) }
    func testPdfOnAMiniInLandscape() throws { try pdf("mini-land", .light, WindowPart.arguments(1133, 744)) }
    func testPdfInTheLargestText() throws { try pdf("largest", .lightPortrait, Self.largest) }

    func testLibraryOnAMini() throws { try library("mini", .lightPortrait, WindowPart.arguments(744, 1133)) }
    func testLibraryOnAMiniInLandscape() throws { try library("mini-land", .light, WindowPart.arguments(1133, 744)) }
    func testLibraryOnA10Inch() throws { try library("10-2", .lightPortrait, WindowPart.arguments(810, 1080)) }
    func testLibraryInHalf() throws { try library("half", .half, []) }
    func testLibraryInAThird() throws { try library("third", .light, WindowPart.arguments(375, 820)) }
    func testLibraryInTheLargestText() throws { try library("largest", .lightPortrait, Self.largest) }

    func testTheTraceExplained() throws { try explained(.light) }
    func testTheTraceExplainedInPortrait() throws { try explained(.lightPortrait) }

    /// Notes and PDF of one piece in the dark theme: the notes with a place, the same bars over the PDF, a message there.
    func testPdfAndNotesDark() throws {
        try WorkedPiece.launched("x-both-dark", .dark, of: self, ["-ml-screens-pdf-notes", "5"]) { walk in
            try walk.openNotes("Пьеса с PDF")
            try WorkedPiece.soundReady(walk)
            let pdf = walk.element(id: "ml-source-pdf")
            walk.shot("x-both-1-notes")
            try walk.press(pdf, "«PDF»")
            try shown(walk)
            try walk.press(walk.button("Повтор места. Место не выбрано"), "«Повтор» with no place")
            try walk.need(walk.said("Чтобы повторять, выберите место в нотах"), "where the place is chosen")
            walk.shot("x-both-2-pdf-message", settle: 0.3)
        }
    }

    /// Sight-reading of the notes and the screen after it (#1357): no system cut at the foot, no paper left there.
    func testSightAndBack() throws { try sightAndBack(.light) }
    func testSightAndBackInPortrait() throws { try sightAndBack(.lightPortrait) }

    private func sightAndBack(_ look: ScreensLook) throws {
        try WorkedPiece.journey("x-sight", look, of: self) { piece in
            let walk = piece.walk
            try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
            try walk.press(walk.button(beginning: "Игра с листа"), "«Игра с листа»")
            try walk.settled(walk.element("Игра с листа"), "the sight-reading cover")
            walk.shot("x-sight-1", settle: 1.5)
            SheetPaper(walk: walk).point(walk.app.windows.firstMatch.frame.width * 0.85, walk.app.windows.firstMatch.frame.midY).tap()
            walk.shot("x-sight-2-next", settle: 1.5)
            try PieceControls(walk: walk).leaveSightReading()
            walk.shot("x-sight-3-left", settle: 1.5)
        }
    }

    func testHalfAQuestionStays() throws { try half(.light) }
    func testHalfAQuestionStaysInPortrait() throws { try half(.lightPortrait) }
    func testHalfAQuestionStaysInHalf() throws { try half(.half) }

    /// Test П1, steps 1–3: half a question typed, the panels away and back, the words still in the field.
    private func half(_ look: ScreensLook) throws {
        try WorkedPiece.journey("x-ask", look, of: self) { piece in
            let walk = piece.walk, field = walk.element(id: "ml-assistant-field")
            try walk.press(walk.element(id: "ml-ask"), "«Спросить»")
            try walk.need(walk.element(id: "ml-assistant"), "the assistant's panel")
            try piece.raise("ml-assistant")
            try walk.press(field, "the question's field")
            field.typeText("Почему здесь")
            walk.shot("x-ask-1-typed")
            let paper = SheetPaper(walk: walk), notes = walk.element(id: "ml-notes").frame
            let margin = paper.point(notes.minX + SheetPaper.margin, notes.minY + 60)
            margin.tap()
            walk.shot("x-ask-2-first-touch", settle: 1)
            if walk.probe()?.on("panels") == true { margin.tap() }
            try paper.gone("the keyboard put away and a touch of the paper")
            walk.shot("x-ask-3-alone", settle: 1)
            try paper.show(margin)
            try walk.see("the words still in the field") { (field.value as? String)?.contains("Почему здесь") == true }
            walk.shot("x-ask-4-back", settle: 1)
        }
    }

    /// The report of the PDF's phase, 6: the piece left while its notes are read, and opened again.
    func testLeavingWhileTheNotesAreRead() throws {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = tests.appendingPathComponent("backend/Unit/MotiffLab.MusicCore.Tests/Import/Vector/Fixtures/fur-elise-a4.pdf").path
        try WorkedPiece.launched("x-read", .light, of: self, ["-ml-screens-pdf-file", file]) { walk in
            try shown(walk)
            try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
            try walk.press(walk.element(id: "ml-more-get-notes"), "«Получить ноты»")
            try walk.press(walk.element(id: "ml-notes-read"), "«Прочитать ноты»", timeout: 30)
            walk.shot("x-read-1-reading", settle: 0)
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            walk.shot("x-read-2-library", settle: 1)
            try walk.press(walk.button(beginning: "fur elise a4"), "the piece again", timeout: 10)
            try walk.until("the piece open", timeout: 60) { ["pdf", "score"].contains($0.screen) && $0.ready }
            walk.shot("x-read-3-again", settle: 2)
            walk.pause(20)
            walk.shot("x-read-4-later")
        }
    }

    private static let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    private func shown(_ walk: Walk) throws {
        try walk.until("the PDF", timeout: 20) { $0.screen == "pdf" && $0.ready }
    }

    private func pdf(_ name: String, _ look: ScreensLook, _ arguments: [String] = [], turned: Bool = false) throws {
        try WorkedPiece.launched("x-pdf-\(name)", look, of: self, ["-ml-screens-pdf", "5"] + arguments) { walk in
            try shown(walk)
            walk.shot("x-pdf-\(name)-1", settle: 1.5)
            try walk.press(walk.element(id: "ml-pages"), "the shelf's middle")
            try walk.need(walk.element(id: "ml-all-pages"), "all the pages")
            walk.shot("x-pdf-\(name)-2-pages", settle: 1.5)
            try walk.press(walk.button("Закрыть панель"), "the list's close")
            try walk.press(walk.tempo(), "the tempo's number")
            try walk.need(walk.element(id: "ml-metronome-panel"), "«Метроном»")
            walk.shot("x-pdf-\(name)-3-metronome", settle: 1)
            try walk.press(walk.button("Закрыть панель"), "the panel's close")
            let more = walk.button("Ещё: о пьесе, источники нот, настройки")
            try walk.press(more, "«Ещё»")
            walk.shot("x-pdf-\(name)-4-more")
            let sight = walk.button("Игра с листа")
            try walk.need(sight, "«Игра с листа» in «Ещё»")
            // In a third of the screen «Ещё» fills the notes' place: the title beside it is touched.
            walk.outside(at: name == "third" ? CGVector(dx: 0.35, dy: 0.07) : CGVector(dx: 0.2, dy: 0.6))
            try walk.see("«Ещё» closed") { !sight.exists }
            try alone(walk, "x-pdf-\(name)-5-alone")
            if turned {
                XCUIDevice.shared.orientation = .landscapeLeft
                try walk.see("the iPad turned") { let window = walk.app.windows.firstMatch.frame; return window.width > window.height }
                walk.shot("x-pdf-\(name)-6-landscape", settle: 2)
                try alone(walk, "x-pdf-\(name)-7-landscape-alone")
            }
            try walk.press(more, "«Ещё» again")
            try walk.press(sight, "«Игра с листа»")
            try walk.need(walk.element("Игра с листа"), "the sight-reading cover")
            walk.shot("x-pdf-\(name)-8-sight", settle: 1.5)
            try PieceControls(walk: walk).leaveSightReading()
            walk.shot("x-pdf-\(name)-9-left", settle: 1.5)
        }
    }

    /// The pages without the panels, by a touch of a page, and the panels back.
    private func alone(_ walk: Walk, _ picture: String) throws {
        let paper = SheetPaper(walk: walk), sheet = walk.element(id: "ml-pdf").frame
        let page = paper.point(sheet.minX + sheet.width / 3, sheet.midY)
        try paper.hide(page)
        walk.shot(picture, settle: 1.5)
        try paper.show(page)
        walk.pause(1)
    }

    /// The library's top with its own sections, then with a selection of a long name open over the list.
    private func library(_ name: String, _ look: ScreensLook, _ arguments: [String]) throws {
        try WorkedPiece.launched("x-library-\(name)", look, of: self, arguments) { walk in
            try walk.need(walk.button("Добавить пьесу"), "the first-launch page", timeout: 20)
            walk.shot("x-library-\(name)-1-first")
            try walk.press(walk.button(beginning: "Für Elise"), "Für Elise", timeout: 10)
            try walk.press(walk.button("Библиотека"), "the way back", timeout: 30)
            try walk.need(walk.button(beginning: "Für Elise"), "the piece in the library", timeout: 10)
            walk.shot("x-library-\(name)-2-recent", settle: 1)
            let sections = walk.button("Разделы")
            if sections.exists {
                try walk.press(sections, "«Разделы»")
                walk.shot("x-library-\(name)-3-sections")
            }
            try walk.press(walk.button(beginning: "Все пьесы"), "«Все пьесы»")
            walk.shot("x-library-\(name)-4-all")
            let search = walk.app.textFields["Название, композитор, тег"]
            try walk.press(search, "the search")
            search.typeText("fur")
            try walk.need(walk.button(beginning: "Für Elise"), "Für Elise found")
            try walk.press(walk.button("Сохранить подборку"), "«Сохранить подборку»")
            let field = walk.app.textFields["Название подборки"]
            try walk.need(field, "the selection's name")
            field.typeText("Пьесы, которые я готовлю к весеннему концерту")
            walk.shot("x-library-\(name)-5-name")
            let save = walk.app.buttons.matching(NSPredicate(format: "label == %@", "Сохранить подборку")).allElementsBoundByIndex
            try walk.press(save.max { $0.frame.midY < $1.frame.midY } ?? walk.button("Сохранить подборку"), "«Сохранить подборку» of the dialog")
            walk.shot("x-library-\(name)-6-long-title", settle: 1.5)
        }
    }

    /// «Где вы работали», its explanation opened by (i) and closed: the message does not move (issue #1333).
    private func explained(_ look: ScreensLook) throws {
        try WorkedPiece.journey("x-trace", look, of: self, ["-ml-screens-takes"]) { piece in
            let walk = piece.walk
            try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
            try walk.press(walk.button("Где вы работали"), "«Где вы работали»", timeout: 10)
            // (i) is not in the tree (VoiceOver reads the words whole): touched right after the words.
            let words = walk.said("След работы")
            let before = try walk.settled(words, "the trace's message").frame
            walk.shot("x-trace-before")
            SheetPaper(walk: walk).point(before.maxX + 30, before.midY).tap()
            walk.shot("x-trace-explained", settle: 1)
            walk.outside()
            try walk.see("the message where it stood") { words.exists && words.frame == before }
            walk.shot("x-trace-closed")
        }
    }
}
