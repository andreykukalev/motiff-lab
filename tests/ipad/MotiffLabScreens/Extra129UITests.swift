import UIKit
import XCTest

/// Throwaway, for the one full run of build 1.29: what no journey of develop pictures. A line written over the notes and
/// kept once the finger that stands for the stylus lifts (`-ml-screens-finger`), the eraser over its middle and «Назад»;
/// the pieces saved by 1.28.1 opened here (`-ml-screens-file`, tests/ipad/x129) with their lines and strokes; «PDF | Ноты»
/// on a printed page; «Вся пьеса» of the same lines; what a PDF prints beside its notes; a recording's segments in their
/// order and its red line by the knob. What must be so is asserted; the rest is for the eye.
@MainActor
final class Extra129UITests: XCTestCase {
    private static let more = "Ещё: о пьесе, источники нот, настройки"
    private static let six = Set(stride(from: 7, through: 103, by: 6))
    private static let own: Set<Int> = [5, 8, 15, 19, 24, 27, 34, 38, 43, 46, 53, 57, 62, 65, 72, 76, 81, 84, 91, 95, 100, 103]
    /// The lines of fur-elise-a4.pdf as the paper has them, by the engine.
    private static let paper: Set<Int> = [6, 12, 17, 22, 27, 32, 36, 42, 48, 54, 60, 66, 72, 78, 83, 88, 94, 100]

    override func setUp() {
        continueAfterFailure = true
    }

    // MARK: - The stylus (#1381, #1398)

    func testALineStaysAndTheEraserTakesWhatIsUnderIt() throws { try stylus(.light) }
    func testALineStaysAndTheEraserTakesWhatIsUnderItInPortrait() throws { try stylus(.lightPortrait) }
    func testALineStaysAndTheEraserTakesWhatIsUnderItDark() throws { try stylus(.dark) }

    private func stylus(_ look: ScreensLook) throws {
        try WorkedPiece.launched("x-stylus", look, of: self, ["-ml-screens-finger", "pen"]) { walk in
            try walk.openFurElise()
            try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
            try WorkedPiece.soundReady(walk)
            walk.shot("x-stylus-1-before", settle: 1)
            let (from, to) = try stretch(walk)
            draw(walk, from, to)
            walk.shot("x-stylus-2-lifted", settle: 0)
            walk.pause(3)
            walk.shot("x-stylus-3-stays")
            // Two short ones between the staves' lines, down.
            draw(walk, CGPoint(x: from.x + 20, y: from.y + 14), CGPoint(x: from.x + 34, y: from.y + 60))
            draw(walk, CGPoint(x: from.x + 50, y: from.y + 14), CGPoint(x: from.x + 64, y: from.y + 60))
            walk.shot("x-stylus-4-three", settle: 1)
            let back = walk.button("Отменить последний штрих")
            try walk.need(back, "«Назад» on the margin")

            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try lastStroke(walk, look)
            walk.launch(["-ml-screens-spoken", "-ml-screens-finger", "eraser"])
            if (try? walk.until("the piece opened again", timeout: 20) { $0.screen == "score" && $0.ready }) == nil { try walk.openNotes("К Элизе") }
            walk.shot("x-stylus-6-opened-again", settle: 2)

            let middle = (from.x + to.x) / 2
            draw(walk, CGPoint(x: middle, y: from.y - 22), CGPoint(x: middle, y: from.y + 22))
            walk.shot("x-stylus-7-cut", settle: 1)
            // Along the line's last quarter.
            draw(walk, CGPoint(x: to.x - (to.x - from.x) / 4, y: to.y), CGPoint(x: to.x + 6, y: to.y))
            walk.shot("x-stylus-8-shorter", settle: 1)
            if walk.button("Отменить последний штрих").exists {
                try walk.press(walk.button("Отменить последний штрих"), "«Назад»")
            } else {
                draw(walk, CGPoint(x: from.x + 20, y: from.y + 36), CGPoint(x: from.x + 40, y: from.y + 36))
                try walk.press(walk.button("Отменить последний штрих"), "«Назад» after one more pass")
            }
            walk.shot("x-stylus-9-one-step-back", settle: 1)
        }
    }

    /// Three lines taken back one by one and brought again, four bars in a line and the usual ones: the marks go with their
    /// bars. How many there are the probe says (`ink`).
    func testStepsBackAndTheLinesOfTheNotesUnderTheMarks() throws {
        try WorkedPiece.launched("x-steps", .light, of: self, ["-ml-screens-finger", "pen"]) { walk in
            try walk.openFurElise()
            try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
            try WorkedPiece.soundReady(walk)
            let (from, to) = try stretch(walk)
            draw(walk, from, to)
            draw(walk, CGPoint(x: from.x + 20, y: from.y + 14), CGPoint(x: from.x + 34, y: from.y + 60))
            draw(walk, CGPoint(x: to.x - 20, y: to.y + 14), CGPoint(x: to.x - 34, y: to.y + 60))
            try walk.until("three lines kept") { $0.int("ink") == 3 }
            for left in [2, 1, 0] {
                try walk.press(walk.button("Отменить последний штрих"), "«Назад»")
                try walk.until("\(left) lines left") { $0.int("ink") == left }
            }
            walk.shot("x-steps-1-none")
            for back in 1...3 {
                try walk.press(walk.button("Вернуть отменённое"), "«Вперёд»")
                try walk.until("\(back) lines again") { $0.int("ink") == back }
            }
            walk.shot("x-steps-2-usual")
            try choose(walk, "4 такта")
            walk.shot("x-steps-3-four", settle: 1.5)
            try choose(walk, "Обычно")
            walk.shot("x-steps-4-usual-again", settle: 1.5)
        }
    }

    /// «Тактов в строке» in «Ещё»: `row` chosen, and the notes drawn again.
    private func choose(_ walk: Walk, _ row: String) throws {
        try walk.press(walk.button(Self.more), "«Ещё»")
        let list = walk.button("Тактов в строке")
        try walk.press(list, "«Тактов в строке»")
        try walk.see("«\(row)» can be chosen", timeout: 10) { walk.button(row).isEnabled }
        try walk.press(walk.button(row), "«\(row)»")
        try walk.see("the list says «\(row)»", timeout: 10) { list.value as? String == row }
        // A finger writes on the notes here: the margin under the open window only closes it.
        walk.outside(at: CGVector(dx: 0.02, dy: 0.5))
        try walk.see("«Ещё» closed") { !list.exists }
        try walk.until("the notes drawn", timeout: 10) { $0.ready && $0.int("ink") == 3 }
    }

    /// The clean paper over bars 1 to 3 of the first line: a line's two ends.
    private func stretch(_ walk: Walk) throws -> (CGPoint, CGPoint) {
        let first = try walk.settled(walk.element("такт 1"), "bar 1", timeout: 10).frame
        let last = try walk.settled(walk.element("такт 3"), "bar 3", timeout: 10).frame
        print("X129 \(walk.tag) bars 1 \(first), 3 \(last)")
        let y = first.minY + 6
        return (CGPoint(x: first.minX + 20, y: y), CGPoint(x: last.maxX - 20, y: y))
    }

    private func draw(_ walk: Walk, _ from: CGPoint, _ to: CGPoint) {
        let zero = walk.app.coordinate(withNormalizedOffset: .zero)
        zero.withOffset(CGVector(dx: from.x, dy: from.y))
            .press(forDuration: 0.05, thenDragTo: zero.withOffset(CGVector(dx: to.x, dy: to.y)), withVelocity: .default, thenHoldForDuration: 0.05)
        walk.pause(0.2)
    }

    /// «О приложении» says how the last stroke ended.
    private func lastStroke(_ walk: Walk, _ look: ScreensLook) throws {
        try WorkedPiece(walk: walk, look: look).section("Настройки")
        if !look.wide { try walk.press(walk.element(id: "ml-settings-sections-open"), "«Разделы» of «Настройки»") }
        try walk.press(walk.button("О приложении"), "«О приложении»")
        try walk.need(walk.said("Последний штрих стилуса"), "the last stroke's row", timeout: 10)
        walk.shot("x-stylus-5-about")
        XCTAssertTrue(walk.said("сохранён и виден на странице").exists, "the last stroke is kept and seen")
    }

    // MARK: - Pieces saved by 1.28.1

    func testSixBarsOf1281() throws { try saved("six", "Шесть тактов из 1.28.1", Self.six, "6 тактов") }
    func testOwnLinesOf1281() throws { try saved("own", "Свои строки из 1.28.1", Self.own, nil) }
    func testAPdfPieceOf1281() throws { try saved("paper", "Из PDF в 1.28.1", Self.paper, "Как в PDF") }

    private func saved(_ name: String, _ title: String, _ starts: Set<Int>, _ choice: String?) throws {
        try file(name, title, .lightPortrait) { walk in
            try asWritten(walk, starts, "\(name), upright")
            walk.shot("x-\(name)-1-upright")
            try walk.press(walk.button(Self.more), "«Ещё»")
            let says = walk.button("Тактов в строке").value as? String ?? "nothing"
            print("X129 \(name): «Тактов в строке» says «\(says)»")
            if let choice { XCTAssertEqual(says, choice) }
            walk.shot("x-\(name)-2-more")
            walk.outside()
            try wholePiece(walk, "x-\(name)-3-whole-upright")
            try turn(walk, .landscapeLeft)
            try asWritten(walk, starts, "\(name), landscape")
            walk.shot("x-\(name)-4-landscape")
            try wholePiece(walk, "x-\(name)-5-whole-landscape")
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.openNotes(title)
            try asWritten(walk, starts, "\(name), opened again")
        }
    }

    /// Four hundred strokes on one page and the next.
    func testManyStrokes() throws {
        try file("strokes", "Много штрихов", .lightPortrait) { walk in
            walk.shot("x-strokes-1-upright", settle: 1)
            try turn(walk, .landscapeLeft)
            walk.shot("x-strokes-2-landscape", settle: 2)
        }
    }

    // MARK: - «Вся пьеса» (#1353)

    func testTheWholePieceBesideAPanel() throws {
        try WorkedPiece.journey("x-whole", .light, of: self) { piece in
            let walk = piece.walk
            walk.shot("x-whole-1-notes")
            try walk.touchInStrip("Вся пьеса")
            try walk.need(walk.element(id: "ml-whole-piece"), "the whole piece")
            walk.pause(2)
            try walk.press(walk.element(id: "ml-ask"), "«Спросить»")
            try walk.settled(walk.element(id: "ml-assistant"), "the assistant's panel")
            walk.shot("x-whole-2-beside", settle: 2)
            try turn(walk, .portrait)
            walk.shot("x-whole-3-beside-upright", settle: 2)
            try piece.closePanel("ml-assistant")
            walk.shot("x-whole-4-upright", settle: 2)
            try walk.press(walk.button("К нотам"), "«К нотам»")
            walk.shot("x-whole-5-notes-upright", settle: 1)
        }
    }

    private func wholePiece(_ walk: Walk, _ picture: String) throws {
        try walk.touchInStrip("Вся пьеса")
        try walk.need(walk.element(id: "ml-whole-piece"), "the whole piece")
        walk.shot(picture, settle: 2.5)
        try walk.press(walk.button("К нотам"), "«К нотам»")
        try walk.see("the notes again") { !walk.element(id: "ml-whole-piece").exists }
        walk.pause(0.5)
    }

    // MARK: - «PDF | Ноты» (#1352, #1385)

    func testTheSameLineInThePdfAndTheNotes() throws { try sameLine(.light) }
    func testTheSameLineInThePdfAndTheNotesInPortrait() throws { try sameLine(.lightPortrait) }

    private func sameLine(_ look: ScreensLook) throws {
        try file("paper", "Из PDF в 1.28.1", look) { walk in
            for (step, page) in ["first", "second"].enumerated() {
                if step > 0 {
                    try walk.turnPage()
                    walk.pause(1.5)
                }
                let before = barsInView(walk)
                walk.shot("x-line-\(page)-1-notes")
                try walk.press(walk.element(id: "ml-source-pdf"), "«PDF»")
                try walk.until("the PDF", timeout: 20) { $0.screen == "pdf" && $0.ready }
                walk.shot("x-line-\(page)-2-pdf", settle: 1.5)
                try walk.press(walk.element(id: "ml-source-notes"), "«Ноты»")
                try walk.until("the notes again", timeout: 20) { $0.screen == "score" && $0.ready }
                walk.pause(1.5)
                walk.shot("x-line-\(page)-3-notes-again")
                let after = barsInView(walk)
                XCTAssertGreaterThan(before.count, 5)
                XCTAssertEqual(after.keys.sorted(), before.keys.sorted(), "the same bars in view, the \(page) page")
                for (bar, frame) in before { XCTAssertEqual(after[bar]?.minY ?? -1, frame.minY, accuracy: 3, "bar \(bar) at its height") }
            }
            // From the PDF's third page the notes come to it.
            try walk.press(walk.element(id: "ml-source-pdf"), "«PDF»")
            try walk.until("the PDF", timeout: 20) { $0.screen == "pdf" && $0.ready }
            try walk.press(walk.button("Вперёд"), "the arrow forward")
            walk.shot("x-line-third-1-pdf", settle: 1.5)
            try walk.press(walk.element(id: "ml-source-notes"), "«Ноты»")
            try walk.until("the notes at that page", timeout: 20) { $0.screen == "score" && $0.ready }
            walk.shot("x-line-third-2-notes", settle: 1.5)
        }
    }

    // MARK: - What a PDF prints (#1382, #1402, #1405)

    func testTheSignsOfAPdfInItsNotes() throws {
        try printed("signs", Self.tests.appendingPathComponent("ipad/x129/signs.pdf").path)
    }

    func testAnOldLilyPondsPdf() throws {
        try printed("polonaise", Self.tests.appendingPathComponent("backend/Unit/MotiffLab.MusicCore.Tests/Import/Vector/Fixtures/polonaise-a4.pdf").path)
    }

    /// Test 11 of the build: four flats and 3/4.
    func testABachPreludeOf2007() throws { try printed("prelude", Self.tests.appendingPathComponent("ipad/x129/prelude.pdf").path) }

    /// Test 10: the lines and the bars' numbers of the paper.
    func testTheLinesOfAPrintedPage() throws {
        try printed("ladieu", Self.tests.appendingPathComponent("ipad/x129/ladieu.pdf").path, starts: [5, 9, 13, 17, 21, 25, 29, 33, 37])
    }

    private func printed(_ name: String, _ path: String, starts: Set<Int>? = nil) throws {
        try WorkedPiece.launched("x-" + name, .lightPortrait, of: self, ["-ml-screens-pdf-file", path]) { walk in
            try walk.until("the PDF", timeout: 20) { $0.screen == "pdf" && $0.ready }
            walk.shot("x-\(name)-1-pdf", settle: 1)
            try walk.press(walk.button(Self.more), "«Ещё»")
            try walk.press(walk.element(id: "ml-more-get-notes"), "«Получить ноты»")
            try walk.press(walk.element(id: "ml-notes-read"), "«Прочитать ноты»", timeout: 30)
            try walk.need(walk.said("Ноты готовы"), "that the notes are ready", timeout: 90)
            try walk.press(walk.button("Открыть ноты"), "«Открыть ноты»")
            try walk.until("the notes", timeout: 30) { $0.screen == "score" && $0.ready }
            try WorkedPiece.soundReady(walk)
            if let starts { try asWritten(walk, starts, name) }
            walk.shot("x-\(name)-2-notes", settle: 1.5)
            try walk.press(walk.tempo(), "the tempo's number")
            walk.shot("x-\(name)-3-tempo", settle: 1)
            print("X129 \(name): «из PDF» in the tempo's window: \(walk.said("из PDF").exists)")
            walk.outside()
            for page in 2...3 {
                guard (try? walk.turnPage()) != nil else { break }
                walk.shot("x-\(name)-4-page-\(page)", settle: 1.5)
            }
            try turn(walk, .landscapeLeft)
            walk.shot("x-\(name)-5-landscape", settle: 1.5)
        }
    }

    // MARK: - «Инструменты» come and go (#1387)

    func testTheToolsComeAndGo() throws {
        try WorkedPiece.journey("x-flash", .lightPortrait, of: self) { piece in
            let walk = piece.walk
            for step in 1...3 {
                try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
                walk.shot("x-flash-\(step)-open", settle: 0)
                try walk.settled(walk.element(id: "ml-tools-panel"), "the tools")
                try walk.press(walk.element(id: "ml-tools"), "«Инструменты» again")
                walk.shot("x-flash-\(step)-closed", settle: 0)
                try walk.see("the tools closed") { !walk.element(id: "ml-tools-panel").exists }
            }
        }
    }

    // MARK: - «ИИ» (#1397)

    func testWhoseModelAnswers() throws { try model(.light) }
    func testWhoseModelAnswersDark() throws { try model(.dark) }

    private func model(_ look: ScreensLook) throws {
        try WorkedPiece.launched("x-model", look, of: self, ["-ml-screens-worked"] + PretendedServer().arguments()) { walk in
            try walk.need(walk.button(look.wide ? "Настройки" : "Разделы"), "the library", timeout: 30)
            try WorkedPiece(walk: walk, look: look).section("Настройки")
            if !look.wide { try walk.press(walk.element(id: "ml-settings-sections-open"), "«Разделы» of «Настройки»") }
            try walk.press(walk.button("ИИ"), "«ИИ»")
            walk.shot("x-model-1-motiff", settle: 1.5)
            let claude = walk.element(id: "ml-settings-model-claude")
            // The choice stays on the simulator: the journeys after this one ask the app's own model.
            defer { try? walk.press(walk.element(id: "ml-settings-model-motiff"), "«Motiff Lab»") }
            try walk.press(claude, "«Claude по вашему ключу»")
            try walk.need(walk.element(id: "ml-settings-key"), "the key's field")
            walk.shot("x-model-2-claude", settle: 1)
        }
    }

    /// Claude chosen and no key kept: the assistant says so and leads to the settings.
    func testTheAssistantAsksForAKey() throws {
        try WorkedPiece.journey("x-key", .light, of: self, ["-ml-assistant-model", "claude"] + PretendedServer().arguments()) { piece in
            let walk = piece.walk
            try walk.press(walk.element(id: "ml-ask"), "«Спросить»")
            try walk.settled(walk.element(id: "ml-assistant"), "the assistant's panel")
            walk.shot("x-key-1-asked", settle: 3)
            try walk.need(walk.said("ключа для него нет"), "that a key is wanted", timeout: 10)
            try walk.press(walk.button("Открыть настройки"), "«Открыть настройки»")
            walk.shot("x-key-2-settings", settle: 1.5)
            try walk.need(walk.button("Сохранить ключ"), "the page «ИИ» with the key's field")
        }
    }

    // MARK: - The recording (#1388)

    func testSegmentsInOrderAndTheRedLineByItsKnob() throws {
        try WorkedPiece.launched("x-recording", .light, of: self, ["-ml-screens-recording"]) { walk in
            try walk.openRecording()
            try walk.until("the wave drawn", timeout: 30) { $0.on("wave") && ($0.int("length") ?? 0) > 0 }
            try knob(walk)
            try walk.press(walk.element(id: "ml-recording-segments"), "«Отрезки»")
            try walk.need(walk.element(id: "ml-panel"), "«Отрезки записи»")
            walk.pause(1)
            // Past the red line, which the knob left at about 0.62 of the row beside the panel.
            try segment(walk, "поздний", 0.72, 0.95)
            try segment(walk, "ранний", 0.1, 0.35)
            let rows = walk.element(id: "ml-panel").buttons
            let early = try walk.need(rows.matching(NSPredicate(format: "label BEGINSWITH %@", "Открыть отрезок «ранний»")).firstMatch, "the early one's row")
            let late = try walk.need(rows.matching(NSPredicate(format: "label BEGINSWITH %@", "Открыть отрезок «поздний»")).firstMatch, "the late one's row")
            XCTAssertLessThan(early.frame.minY, late.frame.minY, "in the order of the sound, not of the saving")
            walk.shot("x-recording-4-order", settle: 1)
        }
    }

    /// The red line put at a third of the first row, then dragged by the knob over the bars, and by the line itself.
    private func knob(_ walk: Walk) throws {
        let row = try walk.settled(walk.waveRow(), "the wave's first row").frame, paper = SheetPaper(walk: walk)
        paper.point(row.minX + row.width * 0.3, row.minY + 20).tap()
        let first = try walk.until("the sound where the wave was touched") { ($0.int("at") ?? 0) > 2_000 }.int("at") ?? 0
        walk.shot("x-recording-1-line")
        paper.point(row.minX + row.width * 0.3, row.minY - 14).press(forDuration: 0.1, thenDragTo: paper.point(row.minX + row.width * 0.6, row.minY - 14))
        walk.pause(0.5)
        let second = try walk.until("the line led by its knob, no segment drawn") { $0["sel"] == "none" && ($0.int("at") ?? 0) > first }.int("at") ?? 0
        XCTAssertEqual(Double(second) / Double(first), 2, accuracy: 0.15, "as far as the finger went")
        walk.shot("x-recording-2-by-the-knob")
        paper.point(row.minX + row.width * 0.6, row.minY + 24).press(forDuration: 0.1, thenDragTo: paper.point(row.minX + row.width * 0.45, row.minY + 24))
        walk.pause(0.5)
        try walk.until("the line led back by itself") { $0["sel"] == "none" && ($0.int("at") ?? 0) < second }
        walk.shot("x-recording-3-by-the-line")
    }

    private func segment(_ walk: Walk, _ name: String, _ from: CGFloat, _ to: CGFloat) throws {
        if walk.probe()?["sel"] != "none" {
            try walk.press(walk.button("Снять место"), "«Снять место»")
            try walk.until("no segment") { $0["sel"] == "none" }
        }
        let row = try walk.settled(walk.waveRow(), "the wave's first row").frame, paper = SheetPaper(walk: walk)
        paper.point(row.minX + row.width * from, row.minY + 20).press(forDuration: 0.1, thenDragTo: paper.point(row.minX + row.width * to, row.minY + 20))
        try walk.until("a segment drawn") { $0.span("sel") != nil }
        walk.pause(1)
        try walk.press(walk.element(id: "ml-segments-save"), "«Сохранить выделенное как отрезок»")
        let field = walk.app.textFields["Название отрезка"]
        try walk.need(field, "the segment's name")
        field.typeText(name)
        try walk.press(walk.button("Сохранить отрезок"), "«Сохранить отрезок»")
        try walk.need(walk.button(beginning: "Открыть отрезок «\(name)»"), "the segment kept", timeout: 10)
    }

    // MARK: - The steps

    private static var tests: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    static func file(_ name: String) -> [String] {
        ["-ml-screens-file", tests.appendingPathComponent("ipad/x129/\(name).motiff.json").path]
    }

    /// The piece of tests/ipad/x129 in an empty library, open on its notes.
    private func file(_ name: String, _ title: String, _ look: ScreensLook, _ body: (Walk) throws -> Void) throws {
        try WorkedPiece.launched("x-" + name, look, of: self, Self.file(name)) { walk in
            try walk.openNotes(title)
            try WorkedPiece.soundReady(walk)
            walk.pause(1)
            try body(walk)
        }
    }

    /// The bars that begin a line now are those of `starts`, of all whose neighbour before is in view too.
    private func asWritten(_ walk: Walk, _ starts: Set<Int>, _ what: String) throws {
        walk.pause(1.5)
        try walk.until("the notes drawn: \(what)", timeout: 30) { $0.screen == "score" && $0.ready }
        let now = barsInView(walk)
        var known: Set<Int> = [], begin: Set<Int> = []
        for (bar, frame) in now {
            guard let before = now[bar - 1] else { continue }
            known.insert(bar)
            // The first line of the right page of two stands higher than the bar before it, at its right.
            if frame.minX < before.minX || frame.minY < before.minY - before.height { begin.insert(bar) }
        }
        print("X129 \(walk.tag) \(what): lines begin at \(begin.sorted()) of bars \(now.keys.min() ?? 0)–\(now.keys.max() ?? 0)")
        XCTAssertGreaterThan(known.count, 5, what)
        XCTAssertEqual(begin.sorted(), known.intersection(starts).sorted(), what)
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

    private func turn(_ walk: Walk, _ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        try walk.see("the iPad turned", timeout: 10) {
            let window = walk.app.windows.firstMatch.frame
            return (window.width > window.height) == (orientation == .landscapeLeft)
        }
        walk.pause(1)
    }
}

/// Throwaway: the switch of a piece with a printed PDF (300 ms, docs/performance.md), and a page with many strokes.
extension SpeedUITests {
    func testX129NotesToPdf() throws { try switched("view-switch.to-pdf", from: "ml-source-notes", to: "ml-source-pdf", screen: "pdf") }
    func testX129PdfToNotes() throws { try switched("view-switch.pdf-to-notes", from: "ml-source-pdf", to: "ml-source-notes", screen: "score") }

    private func switched(_ action: String, from: String, to: String, screen: String) throws {
        try session(.landscapeLeft, ["-ml-screens-reset"] + Extra129UITests.file("paper")) { walk in
            try walk.openNotes("Из PDF в 1.28.1")
            try WorkedPiece.soundReady(walk)
            let other = screen == "pdf" ? "score" : "pdf"
            if screen == "score" { walk.element(id: from).tap() }
            try walk.until("the screen before", timeout: 20) { $0.screen == other && $0.ready }
            walk.pause(1)
            Speed.signposts([SpeedMark(action: action, signpost: "view-switch", budget: .openPiece)], in: self, settle: 0.5, act: {
                walk.element(id: to).tap()
            }, until: {
                walk.probe().map { $0.screen == screen && $0.ready } ?? false
            }, back: {
                walk.element(id: from).tap()
                _ = Speed.wait(since: Speed.now()) { walk.probe().map { $0.screen == other && $0.ready } ?? false }
                walk.pause(1)
            })
        }
    }

    func testX129OpenManyStrokes() throws {
        try session(.landscapeLeft, ["-ml-screens-reset"] + Extra129UITests.file("strokes")) { walk in
            try walk.openNotes("Много штрихов")
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.press(walk.button(beginning: "Все пьесы"), "«Все пьесы»", timeout: 10)
            let line = walk.button(beginning: "Много штрихов")
            try walk.need(line, "the piece's line", timeout: 10)
            Speed.signposts([SpeedMark(action: "open-piece.strokes400", signpost: "open-piece", budget: .openPiece)], in: self, timeout: 30, settle: 0.5, act: {
                line.tap()
            }, until: {
                walk.probe().map { $0.screen == "score" && $0.ready } ?? false
            }, back: {
                walk.button("Библиотека").tap()
                _ = line.waitForExistence(timeout: 10)
                walk.pause(0.5)
            })
        }
    }

    func testX129TurnAPageOfManyStrokes() throws {
        try session(.portrait, ["-ml-screens-reset"] + Extra129UITests.file("strokes")) { walk in
            try walk.openNotes("Много штрихов")
            try WorkedPiece.soundReady(walk)
            let strip = walk.element(id: "ml-strip")
            let next = walk.button("Следующая страница"), previous = walk.button("Предыдущая страница")
            @MainActor func press(_ turn: XCUIElement) {
                if !turn.exists {
                    strip.tap()
                    _ = turn.waitForExistence(timeout: 5)
                }
                turn.tap()
            }
            var first: String?
            Speed.signposts([SpeedMark(action: "page-turn.strokes400", signpost: "page-turn", budget: .pageTurn)], in: self, act: {
                first = strip.value as? String
                press(next)
            }, until: {
                strip.value as? String != first
            }, back: {
                press(previous)
                _ = Speed.wait(since: Speed.now()) { strip.value as? String == first }
                walk.pause(0.5)
            })
        }
    }
}
