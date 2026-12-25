import UIKit
import XCTest

/// Throwaway, for the one full run of build 1.28: what no journey of develop pictures. Which bar begins each line, read
/// from the bars' own places on the sheet, before and after everything that must not move one; the pieces of 1.27 opened
/// here (`-ml-screens-file`, tests/ipad/x128); the assistant as a window; and the panel's place for several pieces.
/// What must be so is asserted; a height or a size is written to the log (`X128`) and judged by the picture.
@MainActor
final class Extra128UITests: XCTestCase {
    private static let more = "Ещё: о пьесе, источники нот, настройки"
    /// The lines of fur-elise-a4.pdf as the paper has them, by the engine (lines of the facade).
    private static let paper: Set<Int> = [6, 12, 17, 22, 27, 32, 36, 42, 48, 54, 60, 66, 72, 78, 83, 88, 94, 100]
    /// The lines written into «Свои строки», which this build would not choose itself.
    private static let own: Set<Int> = [5, 8, 15, 19, 24, 27, 34, 38, 43, 46, 53, 57, 62, 65, 72, 76, 81, 84, 91, 95, 100, 103]
    private static let half = WindowPart.arguments(590, 820)
    private static let mini = WindowPart.arguments(744, 1133)

    override func setUp() {
        continueAfterFailure = true
    }

    // MARK: - Test 1

    func testLinesStandWhateverOpens() throws {
        try WorkedPiece.journey("y-lines", .lightPortrait, of: self) { piece in
            let walk = piece.walk
            let upright = try lines(walk, "upright")
            walk.shot("y-lines-1-upright")
            try turn(walk, .landscapeLeft)
            same(upright, try lines(walk, "turned"), "turned to landscape")
            walk.shot("y-lines-2-landscape")
            try walk.press(walk.element(id: "ml-ask"), "«Спросить»")
            try walk.settled(walk.element(id: "ml-assistant"), "the assistant's panel")
            same(upright, try lines(walk, "beside the assistant, landscape"), "beside the assistant in landscape")
            walk.shot("y-lines-3-landscape-ask")
            try turn(walk, .portrait)
            same(upright, try lines(walk, "beside the assistant, upright"), "beside the assistant upright")
            walk.shot("y-lines-4-upright-ask")
            try piece.closePanel("ml-assistant")
            let back = try lines(walk, "the panel closed")
            same(upright, back, "the panel closed")
            walk.element(id: "ml-notes").pinch(withScale: 1.5, velocity: 1)
            walk.pause(1)
            same(upright, try lines(walk, "two fingers"), "made larger by two fingers")
            walk.shot("y-lines-5-larger")

            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.need(walk.button(beginning: "К Элизе"), "the piece in the library", timeout: 10)
            walk.launch(["-ml-screens-spoken"] + Self.half)
            try turn(walk, .landscapeLeft)
            // The app opens the piece left last by itself.
            if (try? walk.until("the piece opened again", timeout: 20) { $0.screen == "score" && $0.ready }) == nil { try walk.openNotes("К Элизе") }
            same(upright, try lines(walk, "half"), "in half of the screen")
            walk.shot("y-lines-6-half")
        }
    }

    // MARK: - Test 2, 11

    func testTheLineKeepsItsHeight() throws { try height(.light) }
    func testTheLineKeepsItsHeightInPortrait() throws { try height(.lightPortrait) }

    private func height(_ look: ScreensLook) throws {
        try WorkedPiece.journey("y-height", look, of: self) { piece in
            let walk = piece.walk
            // The red line alone, in a line of its own.
            try WorkedPiece.spot(of: 14, at: 0.3, walk).tap()
            try walk.until("the cursor in bar 14, no place") { $0.span("sel") == nil && ($0.int("tick") ?? 0) > 9000 }
            try besideTools(piece, bar: 14, "y-height-1-cursor")
            // By the finger: the arrows would go on from the cursor.
            try PieceControls(walk: walk).choose(10, 11, 6480..<7920)
            try besideTools(piece, bar: 10, "y-height-2-place")

            // «Спросить» and its field: the keyboard moves the field, not the notes.
            try walk.press(walk.element(id: "ml-ask"), "«Спросить»")
            try walk.settled(walk.element(id: "ml-assistant"), "the assistant's panel")
            let before = try walk.settled(walk.element("такт 10"), "bar 10 beside the assistant").frame
            try walk.press(walk.element(id: "ml-assistant-field"), "the question's field")
            walk.pause(1)
            let typing = try walk.settled(walk.element("такт 10"), "bar 10 with the field touched").frame
            XCTAssertEqual(typing.minY, before.minY, accuracy: 3, "the notes stand as the field rises")
            walk.shot("y-height-3-field")
            try piece.closePanel("ml-assistant")

            // Two fingers beside the panel (test 11).
            try piece.tools()
            walk.pause(1)
            let beside = try lines(walk, "beside the tools")
            walk.element(id: "ml-notes").pinch(withScale: 1.6, velocity: 1)
            walk.pause(1)
            same(beside, try lines(walk, "larger beside the tools"), "larger beside the tools")
            walk.shot("y-height-4-larger-beside")
            note(walk, "bar 10 larger beside the tools")
            try piece.closePanel()
            walk.pause(1)
            note(walk, "bar 10 after the panel")
            walk.shot("y-height-5-larger-closed")
        }
    }

    /// The line of `bar` as «Инструменты» open and close: on the screen beside them, and as it was after them.
    private func besideTools(_ piece: WorkedPiece, bar: Int, _ picture: String) throws {
        let walk = piece.walk, name = "такт \(bar)"
        walk.pause(1)
        let before = try walk.settled(walk.element(name), "bar \(bar)").frame
        walk.shot(picture + "-a-before")
        try piece.tools()
        walk.pause(1)
        let beside = try walk.settled(walk.element(name), "bar \(bar) beside the tools").frame
        walk.shot(picture + "-b-beside")
        try piece.closePanel()
        walk.pause(1)
        let after = try walk.settled(walk.element(name), "bar \(bar) after them").frame
        walk.shot(picture + "-c-after")
        print("X128 \(walk.tag) height of bar \(bar): before \(before) beside \(beside) after \(after)")
        if !piece.look.landscape { XCTAssertLessThan(beside.width, before.width, "the notes smaller beside the panel") }
        XCTAssertEqual(after.minY, before.minY, accuracy: 3, "bar \(bar) after the panel stands where it stood")
        XCTAssertEqual(after.width, before.width, accuracy: 3, "as large as it was")
    }

    private func note(_ walk: Walk, _ what: String) {
        print("X128 \(walk.tag) \(what): \(walk.element("такт 10").exists ? "\(walk.element("такт 10").frame)" : "NOT IN VIEW")")
    }

    // MARK: - Test 3

    func testFourBarsInALineStay() throws {
        try WorkedPiece.journey("y-four", .lightPortrait, of: self) { piece in
            let walk = piece.walk
            let usual = try lines(walk, "usual")
            try choose(walk, "4 такта", picture: "y-four-1-list")
            let four = try lines(walk, "four")
            for bar in four.known where bar > 1 { XCTAssertEqual(four.starts.contains(bar), bar % 4 == 1, "bar \(bar), four in a line") }
            walk.shot("y-four-2")
            try openAgain(walk, "four bars in a line")
            same(four, try lines(walk, "four, opened again"), "four after the piece was closed")
            try choose(walk, "Обычно")
            same(usual, try lines(walk, "usual again"), "«Обычно» again")
            for spacing in ["Плотные", "Ровные"] {
                try bars(walk, spacing)
                same(usual, try lines(walk, spacing), "«\(spacing)»")
                walk.shot("y-four-3-" + (spacing == "Ровные" ? "even" : "dense"))
            }
            try openAgain(walk, "«Обычно»")
        }
    }

    /// Left for the library and opened again, timed from the touch of its line (the walk looks four times a second).
    private func openAgain(_ walk: Walk, _ what: String) throws {
        let piece = walk.probe()?.int("piece")
        try walk.press(walk.button("Библиотека"), "«Библиотека»")
        try walk.press(walk.button(beginning: "К Элизе"), "the piece in the library", timeout: 10)
        let touched = Date().addingTimeInterval(-0.5)
        let open = try walk.until("the piece open again", timeout: 30) { $0.screen == "score" && $0.ready && $0.int("piece") != piece }
        print("X128 TIME open again with \(what): \(String(format: "%.1f", Date().timeIntervalSince(touched))) s, \(open.line)")
    }

    // MARK: - Tests 4, 13

    func testNotesOnTheLinesOfTheirPdf() throws {
        let tests = Self.tests.appendingPathComponent("backend/Unit/MotiffLab.MusicCore.Tests/Import/Vector/Fixtures/fur-elise-a4.pdf").path
        try WorkedPiece.launched("y-pdf", .lightPortrait, of: self, ["-ml-screens-pdf-file", tests]) { walk in
            try walk.until("the PDF", timeout: 20) { $0.screen == "pdf" && $0.ready }
            walk.shot("y-pdf-1-paper")
            try walk.press(walk.button(Self.more), "«Ещё»")
            try walk.press(walk.element(id: "ml-more-get-notes"), "«Получить ноты»")
            try walk.press(walk.element(id: "ml-notes-read"), "«Прочитать ноты»", timeout: 30)
            try walk.need(walk.said("Ноты готовы"), "that the notes are ready", timeout: 60)
            try walk.press(walk.button("Открыть ноты"), "«Открыть ноты»")
            try walk.until("the notes", timeout: 30) { $0.screen == "score" && $0.ready }
            let read = try lines(walk, "read from the PDF")
            onPaper(read, "the notes just read")
            walk.shot("y-pdf-2-notes")
            try walk.turnPage()
            walk.pause(1)
            onPaper(try lines(walk, "the second page"), "the second page")
            walk.shot("y-pdf-3-notes-page-2")
            try walk.press(walk.element(id: "ml-source-pdf"), "«PDF»")
            try walk.until("the PDF at that page", timeout: 20) { $0.screen == "pdf" && $0.ready }
            walk.shot("y-pdf-4-paper-page-2")
            try turn(walk, .landscapeLeft)
            try walk.press(walk.element(id: "ml-source-notes"), "«Ноты»")
            try walk.until("the notes again", timeout: 30) { $0.screen == "score" && $0.ready }
            onPaper(try lines(walk, "landscape"), "in landscape")
            walk.shot("y-pdf-5-notes-landscape")
            try walk.press(walk.button(Self.more), "«Ещё»")
            XCTAssertTrue(walk.button("Плотные").isSelected, "«Плотные» for notes from a PDF")
            XCTAssertEqual(walk.button("Тактов в строке").value as? String, "Как в PDF")
            walk.shot("y-pdf-6-more")
            walk.outside()
            try bars(walk, "Ровные")
            let even = try lines(walk, "even")
            onPaper(even, "«Ровные»")
            XCTAssertTrue(even.known.contains(6), "«Ровные»: the first page still in view (#1374)")
            walk.shot("y-pdf-7-even")
            try bars(walk, "Плотные")
            onPaper(try lines(walk, "dense"), "«Плотные» again")
            try piecePanel(walk, "y-pdf-8-beside")
        }
    }

    private func piecePanel(_ walk: Walk, _ picture: String) throws {
        try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
        try walk.settled(walk.element(id: "ml-tools-panel"), "the tools")
        onPaper(try lines(walk, "beside the tools"), "beside the tools")
        walk.shot(picture)
    }

    // MARK: - Tests 5, 9, 12

    /// A piece whose notes 1.27 read from a PDF, «Размер нот» 130 %, with strokes over two bars.
    func testAPdfPieceOf127() throws {
        try file("old-pdf", "Из PDF в 1.27", .lightPortrait) { walk in
            let now = try lines(walk, "as before 1.28")
            walk.shot("y-old-1-now")
            try choose(walk, "Как в PDF", picture: "y-old-2-list", wait: 60)
            onPaper(try lines(walk, "as in the PDF"), "«Как в PDF»")
            walk.shot("y-old-3-as-in-pdf")
            try turn(walk, .landscapeLeft)
            onPaper(try lines(walk, "as in the PDF, landscape"), "«Как в PDF» in landscape")
            walk.shot("y-old-4-as-in-pdf-landscape")
            try choose(walk, "Как сейчас")
            same(now, try lines(walk, "as before, landscape"), "«Как сейчас» in landscape")
            walk.shot("y-old-5-now-landscape")
            try turn(walk, .portrait)
            same(now, try lines(walk, "as before again"), "«Как сейчас» again")
        }
    }

    /// A piece without a PDF at «Размер нот» 130 % in 1.27: a number of bars is chosen for it, and a turn keeps it.
    func testAPieceWithLargerNotesOf127() throws {
        try file("old-plain", "Без PDF в 1.27", .lightPortrait) { walk in
            let upright = try lines(walk, "larger notes of 1.27")
            walk.shot("y-larger-1-upright")
            try walk.press(walk.button(Self.more), "«Ещё»")
            let chosen = walk.button("Тактов в строке").value as? String ?? ""
            XCTAssertTrue(chosen.first?.isNumber == true, "a number of bars, not «\(chosen)»")
            print("X128 larger notes of 1.27 are «\(chosen)»")
            walk.shot("y-larger-2-more")
            walk.outside()
            try turn(walk, .landscapeLeft)
            same(upright, try lines(walk, "larger notes, landscape"), "turned")
            walk.shot("y-larger-3-landscape")
        }
    }

    /// The tester's own: lines written into the piece stand though this build would choose others; the strokes stay with
    /// their bars as the lines change and come back.
    func testLinesOfThePieceAreNotTheEngines() throws {
        try file("kept", "Свои строки", .lightPortrait) { walk in
            let own = Self.own
            func asWritten(_ now: Lines, _ what: String) {
                XCTAssertGreaterThan(now.known.count, 5, what)
                XCTAssertEqual(now.starts.sorted(), now.known.intersection(own).sorted(), what)
            }
            asWritten(try lines(walk, "written lines"), "the lines written into the piece")
            walk.shot("y-kept-1")
            try choose(walk, "4 такта")
            walk.shot("y-kept-2-four")
            try choose(walk, "Обычно")
            asWritten(try lines(walk, "written lines again"), "the lines written, back")
            walk.shot("y-kept-3-back")
            try turn(walk, .landscapeLeft)
            asWritten(try lines(walk, "written lines, landscape"), "in landscape")
            walk.shot("y-kept-4-landscape")
        }
    }

    // MARK: - Test 6

    func testLinesThatCouldNotBeRead() throws {
        try file("unread", "Тест 6", .lightPortrait) { walk in
            try walk.press(walk.button(Self.more), "«Ещё»")
            try walk.press(walk.button("Сведения о пьесе"), "«Сведения о пьесе»")
            try walk.need(walk.element(id: "ml-lines-unread"), "«Строки PDF не прочитались»", timeout: 10)
            walk.shot("y-unread-1-details", settle: 1)
            // The dialog has no ×: the dimmed screen round it closes it.
            walk.outside(at: CGVector(dx: 0.03, dy: 0.5))
            try walk.see("the details closed") { !walk.element(id: "ml-lines-unread").exists }
            try walk.press(walk.button(Self.more), "«Ещё» again")
            let list = walk.button("Тактов в строке")
            XCTAssertEqual(try walk.need(list, "«Тактов в строке»").value as? String, "Обычно")
            try walk.press(list, "«Тактов в строке»")
            XCTAssertFalse(try walk.need(walk.button("Как в PDF"), "«Как в PDF» in the list").isEnabled, "pale, not to be chosen")
            walk.shot("y-unread-2-list")
        }
    }

    // MARK: - Test 7

    func testTheAssistantAsAWindowInHalf() throws { try window("half", .half, []) }
    func testTheAssistantAsAWindowOnAMini() throws { try window("mini", .lightPortrait, Self.mini) }

    private func window(_ name: String, _ look: ScreensLook, _ arguments: [String]) throws {
        var server = try PretendedServer()
        try server.answers("whatIsThis")
        try WorkedPiece.journey("y-window-\(name)", look, of: self, arguments + (try server.arguments())) { piece in
            let walk = piece.walk, back = walk.element(id: "ml-panel-back"), send = walk.element(id: "ml-assistant-send")
            try piece.next(WorkedPiece.second)
            walk.pause(1)
            let size = try walk.settled(walk.element("такт 6"), "bar 6").frame
            walk.shot("y-window-\(name)-1-notes")
            try walk.press(walk.element(id: "ml-ask"), "«Спросить»")
            try walk.need(back, "«К нотам» over the whole width")
            let field = walk.element(id: "ml-assistant-field")
            try walk.press(field, "the question's field")
            field.typeText(try server.question("whatIsThis"))
            walk.shot("y-window-\(name)-2-question")
            try walk.press(send, "«Отправить вопрос»")
            try walk.need(walk.element(id: "ml-assistant-consent"), "the consent's card", timeout: 15)
            try walk.press(walk.button("Согласиться"), "«Согласиться»")
            try walk.press(send, "«Отправить вопрос» again")
            let words = try walk.settled(walk.said("приложение нашло ход"), "the answer's first part", timeout: 15).frame
            walk.shot("y-window-\(name)-3-answer")
            // «1–8», the second word of the paragraph's first line.
            walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: words.minX + 28, dy: words.minY + 11)).tap()
            try walk.see("the notes in place of the window", timeout: 10) { !back.isHittable }
            try walk.settled(walk.element("такт 1"), "the bars of the answer in view", timeout: 10)
            walk.shot("y-window-\(name)-4-bars", settle: 1)
            try walk.press(walk.element(id: "ml-ask"), "«Спросить» again")
            // Whether the window is over the notes is for the picture: XCUITest calls its button not hittable either way.
            try walk.see("the same answer") { back.exists && walk.said("приложение нашло ход").exists }
            walk.pause(1)
            walk.shot("y-window-\(name)-5-again")
            try walk.press(back, "«К нотам»")
            walk.pause(1)
            try WorkedPiece.spot(of: 6, at: 0.1, walk).tap()
            try walk.until("the notes take the touch again, the place as it was") { probe in
                probe.span("sel") == WorkedPiece.second && (probe.int("tick") ?? 0) > WorkedPiece.second.lowerBound
            }
            let after = try walk.settled(walk.element("такт 6"), "bar 6 after").frame
            XCTAssertEqual(after.width, size.width, accuracy: 2, "the notes as large as at the start")
            walk.shot("y-window-\(name)-6-notes")
        }
    }

    // MARK: - Test 8

    func testHalfAQuestionStays() throws { try halfAQuestion(.light) }
    func testHalfAQuestionStaysInPortrait() throws { try halfAQuestion(.lightPortrait) }
    func testHalfAQuestionStaysDark() throws { try halfAQuestion(.dark) }

    private func halfAQuestion(_ look: ScreensLook) throws {
        try WorkedPiece.journey("y-question", look, of: self) { piece in
            let walk = piece.walk, field = walk.element(id: "ml-assistant-field")
            try piece.next(WorkedPiece.second)
            try walk.press(walk.element(id: "ml-ask"), "«Спросить»")
            try walk.need(walk.element(id: "ml-assistant"), "the assistant's panel")
            try walk.press(field, "the question's field")
            field.typeText("Почему здесь")
            walk.shot("y-question-1-typed")
            let paper = SheetPaper(walk: walk), notes = walk.element(id: "ml-notes").frame
            let margin = paper.point(notes.minX + SheetPaper.margin, notes.minY + 60)
            // The first touch may only put the keyboard away.
            margin.tap()
            walk.pause(1)
            if walk.probe()?.on("panels") == true { margin.tap() }
            try paper.gone("the keyboard put away and a touch of the paper")
            try walk.settled(walk.element("такт 6"), "the chosen line in view")
            walk.shot("y-question-2-alone", settle: 1)
            try paper.show(margin)
            try walk.see("the words still in the field") { (field.value as? String)?.contains("Почему здесь") == true }
            walk.shot("y-question-3-back", settle: 1)
        }
    }

    // MARK: - The panel's place, one for every piece of an iPad

    func testThePanelsPlaceOnAMini() throws { try place("mini", .lightPortrait, Self.mini, window: true) }
    func testThePanelsPlaceOnA10Inch() throws { try place("10-2", .lightPortrait, WindowPart.arguments(810, 1080), window: false) }
    func testThePanelsPlaceInHalf() throws { try place("half", .half, [], window: true) }

    private func place(_ name: String, _ look: ScreensLook, _ arguments: [String], window: Bool) throws {
        let pieces = ["-ml-screens-worked", "-ml-screens-pdf-notes", "5", "-ml-screens-file", Self.file("old-pdf")]
        try WorkedPiece.launched("y-place-\(name)", look, of: self, pieces + arguments) { walk in
            for (step, title) in ["К Элизе", "Пьеса с PDF", "Из PDF в 1.27"].enumerated() {
                try walk.openNotes(title)
                walk.pause(1)
                try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
                try walk.settled(walk.element(id: "ml-tools-panel"), "the tools")
                XCTAssertEqual(walk.element(id: "ml-panel-back").exists, window, "«\(title)»: a window, as every piece")
                walk.shot("y-place-\(name)-\(step + 1)")
                try walk.press(walk.element(id: "ml-tools"), "«Инструменты» again")
                try walk.see("the tools closed") { !walk.element(id: "ml-tools-panel").exists }
                try walk.press(walk.button("Библиотека"), "«Библиотека»")
            }
        }
    }

    /// A PDF's panel and a recording's in half of the screen, where the notes' is a window.
    func testAPdfsPanelInHalf() throws {
        try WorkedPiece.launched("y-pdf-half", .half, of: self, ["-ml-screens-pdf", "5"]) { walk in
            try walk.until("the PDF", timeout: 20) { $0.screen == "pdf" && $0.ready }
            try walk.press(walk.tempo(), "the tempo's number")
            try walk.need(walk.element(id: "ml-metronome-panel"), "«Метроном»")
            XCTAssertTrue(walk.element(id: "ml-panel-back").exists, "a window")
            walk.shot("y-pdf-half")
        }
    }

    func testARecordingsPanelInHalf() throws {
        try WorkedPiece.launched("y-recording-half", .half, of: self, ["-ml-screens-recording"]) { walk in
            try walk.openRecording()
            try walk.press(walk.element(id: "ml-recording-sound"), "«Звук»")
            try walk.need(walk.element(id: "ml-panel"), "«Звук записи»")
            XCTAssertTrue(walk.element(id: "ml-panel-back").exists, "a window")
            walk.shot("y-recording-half")
        }
    }

    // MARK: - #1360

    func testSightAndBackInPortrait() throws {
        try WorkedPiece.journey("y-sight", .lightPortrait, of: self) { piece in
            let walk = piece.walk
            try walk.press(walk.button(Self.more), "«Ещё»")
            try walk.press(walk.button(beginning: "Игра с листа"), "«Игра с листа»")
            try walk.settled(walk.element("Игра с листа"), "the sight-reading cover")
            walk.shot("y-sight-1", settle: 1.5)
            let screen = walk.app.windows.firstMatch.frame
            SheetPaper(walk: walk).point(screen.width * 0.85, screen.midY).tap()
            walk.shot("y-sight-2-next", settle: 1.5)
            try PieceControls(walk: walk).leaveSightReading()
            walk.shot("y-sight-3-left", settle: 1.5)
        }
    }

    // MARK: - The steps

    private static var tests: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private static func file(_ name: String) -> String {
        tests.appendingPathComponent("ipad/x128/\(name).motiff.json").path
    }

    /// The piece of tests/ipad/x128 in an empty library, open on its notes.
    private func file(_ name: String, _ title: String, _ look: ScreensLook, _ body: (Walk) throws -> Void) throws {
        try WorkedPiece.launched("y-" + name, look, of: self, ["-ml-screens-file", Self.file(name)]) { walk in
            try walk.openNotes(title)
            try WorkedPiece.soundReady(walk)
            walk.pause(1)
            try body(walk)
        }
    }

    /// The bars of the sheet whose neighbour before is in view too, and those of them a line begins with.
    private struct Lines {
        var known: Set<Int> = []
        var starts: Set<Int> = []
    }

    /// Which bars begin a line now, once the sheet stands still: two looks a moment apart say the same.
    private func lines(_ walk: Walk, _ what: String) throws -> Lines {
        walk.pause(1.5)
        try walk.until("the notes drawn: \(what)", timeout: 30) { $0.screen == "score" && $0.ready }
        var last: [Int: CGRect] = [:]
        for _ in 1...8 {
            let now = barsInView(walk)
            if now.count > 3, now.keys.sorted() == last.keys.sorted(), now.allSatisfy({ abs($0.value.minY - last[$0.key]!.minY) < 2 }) {
                var found = Lines()
                for (bar, frame) in now {
                    guard let before = now[bar - 1] else { continue }
                    found.known.insert(bar)
                    if frame.minX < before.minX { found.starts.insert(bar) }
                }
                print("X128 \(walk.tag) \(what): lines begin at \(found.starts.sorted()) of bars \(now.keys.min() ?? 0)–\(now.keys.max() ?? 0)")
                return found
            }
            last = now
            walk.pause(0.5)
        }
        throw walk.miss("the bars of the sheet do not stand still: \(what)")
    }

    /// The bars in view by their number, the pickup 0, out of one snapshot of the tree.
    private func barsInView(_ walk: Walk) -> [Int: CGRect] {
        guard let root = try? walk.app.snapshot() else { return [:] }
        var bars: [Int: CGRect] = [:]
        var left: [XCUIElementSnapshot] = [root]
        while let node = left.popLast() {
            if node.elementType == .webView { continue }
            let words = node.label.split(separator: " ")
            let number = words.first == "затакт" ? 0 : words.count > 1 && words[0] == "такт" ? Int(words[1].filter(\.isNumber)) : nil
            if let number, node.frame.height > 20, node.frame.width > (bars[number]?.width ?? 0) { bars[number] = node.frame }
            left.append(contentsOf: node.children)
        }
        return bars
    }

    /// Every bar seen both times begins a line both times or neither.
    private func same(_ before: Lines, _ now: Lines, _ what: String) {
        let both = before.known.intersection(now.known)
        XCTAssertGreaterThan(both.count, 5, "\(what): too few bars seen both times")
        XCTAssertEqual(now.starts.intersection(both).sorted(), before.starts.intersection(both).sorted(), "the lines are the same: \(what)")
    }

    private func onPaper(_ now: Lines, _ what: String) {
        let paper = Self.paper
        XCTAssertGreaterThan(now.known.count, 5, what)
        XCTAssertEqual(now.starts.sorted(), now.known.intersection(paper).sorted(), "the paper's lines: \(what)")
    }

    private func turn(_ walk: Walk, _ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        try walk.see("the iPad turned", timeout: 10) {
            let window = walk.app.windows.firstMatch.frame
            return (window.width > window.height) == (orientation == .landscapeLeft)
        }
    }

    /// «Тактов в строке» in «Ещё»: `row` chosen, as its button then says, and the notes drawn again.
    private func choose(_ walk: Walk, _ row: String, picture: String? = nil, wait: TimeInterval = 10) throws {
        try walk.press(walk.button(Self.more), "«Ещё»")
        let list = walk.button("Тактов в строке")
        try walk.press(list, "«Тактов в строке»")
        try walk.see("«\(row)» can be chosen", timeout: 10) { walk.button(row).isEnabled }
        if let picture { walk.shot(picture) }
        let drawn = renders(walk)
        try walk.press(walk.button(row), "«\(row)»")
        let touched = Date().addingTimeInterval(-0.5)
        // Timed while «Ещё» is still open, where the probe can be read under it.
        while let probe = walk.probe(), Date().timeIntervalSince(touched) < wait {
            guard (probe.int("renders") ?? 0) > drawn, probe.ready else { walk.pause(0.1); continue }
            print("X128 TIME «\(row)» drawn: \(String(format: "%.1f", Date().timeIntervalSince(touched))) s, \(probe.line)")
            break
        }
        try walk.see("the list says «\(row)»", timeout: wait) { list.value as? String == row }
        walk.outside()
        try walk.see("«Ещё» closed") { !list.exists }
        drawnAgain(walk, after: drawn, "«\(row)»", wait)
    }

    /// «Такты»: even or dense.
    private func bars(_ walk: Walk, _ spacing: String) throws {
        try walk.press(walk.button(Self.more), "«Ещё»")
        let choice = walk.button(spacing)
        let drawn = renders(walk)
        try walk.press(choice, "«\(spacing)»")
        try walk.see("«\(spacing)» chosen") { choice.isSelected }
        walk.outside()
        try walk.see("«Ещё» closed") { !choice.exists }
        drawnAgain(walk, after: drawn, "«\(spacing)»", 10)
    }

    private func renders(_ walk: Walk) -> Int { walk.probe()?.int("renders") ?? 0 }

    /// The notes engraved once more since `drawn`, or `wait` seconds gone: the lines, looked at next, say what came of it.
    private func drawnAgain(_ walk: Walk, after drawn: Int, _ what: String, _ wait: TimeInterval) {
        let again = try? walk.until("drawn again", timeout: wait) { ($0.int("renders") ?? 0) > drawn && $0.ready }
        print("X128 \(walk.tag) \(what): \(again == nil ? "NOT ENGRAVED AGAIN" : "engraved again") in \(Int(wait)) s")
    }
}
