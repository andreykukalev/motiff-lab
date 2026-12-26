import UIKit
import XCTest

/// «Ассистент» over «К Элизе» worked at (WorkedPiece), answered by a pretended API (PretendedServer): a first question with
/// its consent, an answer as it is written, stopped and asked again, whole with what it stands on, what the assistant cannot
/// say, no network (canvas B-24, B-24c, B-24d, B-24i, B-15); what the app does by words with the way back, and an
/// observation kept (B-24e, B-24h, B-155); it waits under the PDF; and with nobody signed in, the way to sign in (B-24k, AC-04, AC-05).
@MainActor
final class PolkaAssistantUITests: XCTestCase {
    func testAQuestionAndItsAnswer() throws { try answered(.light) }
    func testAQuestionAndItsAnswerDark() throws { try answered(.dark) }

    func testWhatIsDoneByWords() throws { try done(.light) }
    func testWhatIsDoneByWordsDark() throws { try done(.dark) }

    func testAQuestionWithNobodySignedIn() throws { try signedOut(.light) }
    func testAQuestionWithNobodySignedInDark() throws { try signedOut(.dark) }

    /// The answer is of the notes (E-pdf-20): the piece's PDF shows without it, and it is there again with the notes, whose
    /// bars touched in it show ringed; the panel closed, the ring goes.
    func testAnAnswerWaitsUnderThePdfAndRingsItsBarsInTheNotes() throws {
        var server = try PretendedServer()
        try server.answers("whatIsThis")
        try WorkedPiece.launched("assistant-pdf", .light, of: self, ["-ml-screens-pdf-notes", "5"] + server.arguments()) { walk in
            let piece = WorkedPiece(walk: walk, look: .light)
            try walk.openNotes("Пьеса с PDF")
            let start = try walk.until("the notes at their start") { $0.int("scroll") != nil }
            try open(piece)
            try ask(server.question("whatIsThis"), piece)
            try agree(piece) {}
            try send(piece)
            try walk.need(walk.said("приложение нашло ход"), "the answer's first part", timeout: 15)
            try walk.press(walk.element(id: "ml-source-pdf"), "«PDF»")
            try walk.until("the PDF", timeout: 20) { $0.screen == "pdf" && $0.ready }
            XCTAssertFalse(walk.element(id: "ml-assistant").exists, "the notes' panel over the PDF")
            try walk.press(walk.element(id: "ml-source-notes"), "«Ноты»")
            try walk.until("the notes", timeout: 10) { $0.screen == "score" && $0.ready }
            let words = try walk.need(walk.said("приложение нашло ход"), "the answer again").frame
            // «1–8», the second word of the paragraph's first line.
            walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: words.minX + 28, dy: words.minY + 11)).tap()
            let ring = try walk.until("the notes with bars 1–8 ringed", timeout: 10) { $0.screen == "score" && $0.span("ring") != nil }.span("ring")
            try walk.need(walk.element(id: "ml-assistant"), "the answer beside the notes")
            walk.shot("assistant-pdf-ring")
            try walk.until("the ring stays, its bars in view") {
                $0.span("ring") == ring && $0["scroll"] == start["scroll"] && $0["across"] == start["across"]
            }
            // Test П1: the answer put away takes its ring with it, and is back with it.
            let paper = SheetPaper(walk: walk)
            try paper.hide()
            try walk.until("no ring without the answer") { $0.span("ring") == nil }
            walk.shot("assistant-pdf-ring-away")
            try paper.show()
            try walk.until("the ring with the answer again") { $0.span("ring") == ring }
            try piece.closePanel("ml-assistant")
            try walk.until("no ring with the panel closed") { $0.span("ring") == nil }
        }
    }

    private func answered(_ look: ScreensLook) throws {
        var server = try PretendedServer()
        try server.begins("whatIsThis", parts: 1)
        try server.answers("whatIsThis")
        try server.answers("noComposer")
        try server.answers("undetermined")
        try WorkedPiece.journey("assistant", look, of: self, server.arguments()) { piece in
            let walk = piece.walk
            try open(piece)
            walk.shot("assistant-1-empty")
            try ask(server.question("whatIsThis"), piece)
            try agree(piece) { walk.shot("assistant-2-consent") }

            // The first part of the answer is there and the rest is on its way.
            try send(piece)
            try walk.need(walk.said("Что звучит"), "the answer's first part", timeout: 15)
            XCTAssertFalse(walk.element("Почему так звучит").exists, "the second part has not come yet")
            walk.shot("assistant-3-being-written")
            try piece.closePanel("ml-assistant")
            try walk.press(walk.element(id: "ml-ask"), "«Спросить»")
            try walk.need(walk.said("Ответ остановлен"), "the answer stopped with the panel, its part kept")
            walk.shot("assistant-4-stopped")
            try walk.press(walk.button("Спросить ещё раз"), "«Спросить ещё раз»")
            try send(piece)
            try walk.need(walk.element("Почему так звучит"), "the answer's second part", timeout: 15)
            walk.shot("assistant-5-whole")
            walk.element(id: "ml-assistant").scrollViews.firstMatch.swipeUp()
            walk.shot("assistant-6-whole-end")

            try ask(server.question("noComposer"), piece)
            try send(piece)
            try walk.need(walk.said("Композитор не указан"), "what the assistant cannot compare with", timeout: 15)
            walk.shot("assistant-7-no-composer")
            try ask(server.question("undetermined"), piece)
            try send(piece)
            try walk.need(walk.said("Слышится ля минор"), "the answer about a chord the app did not name", timeout: 15)
            walk.shot("assistant-8-undetermined")

            // No turn is left: the next question finds no network and stays in the field.
            try ask("А в левой руке?", piece)
            try send(piece)
            try walk.need(walk.button("Проверить ещё раз"), "the way to look for the network again", timeout: 15)
            walk.shot("assistant-9-offline")
        }
    }

    private func done(_ look: ScreensLook) throws {
        var server = try PretendedServer()
        server.asks([("app.choose", ["place": ["bars": NSNull(), "phrase": 1, "part": NSNull()] as [String: Any]]),
                     ("app.speed", ["percent": 60, "change": NSNull()]), ("app.repeat", ["on": true]), ("app.play", [:])])
        try server.answers("playSlower")
        server.asks([("observation.offer", ["text": "Если мелодия качается на полутон, а бас стоит, это держит напряжение без смены аккорда."])])
        try server.answers("remember")
        try WorkedPiece.journey("assistant-done", look, of: self, server.arguments()) { piece in
            let walk = piece.walk
            try open(piece)
            try ask(server.question("playSlower"), piece)
            try agree(piece) {}
            try send(piece)
            try walk.until("the theme goes round", timeout: 20) { $0.span("sel") == WorkedPiece.theme && $0.on("playing") && $0.on("loop") }
            let back = walk.element(id: "ml-assistant-back")
            try walk.need(back, "«Вернуть как было»", timeout: 10)
            walk.shot("assistant-done-1")
            try walk.press(back, "«Вернуть как было»")
            try walk.need(walk.said("Всё как было"), "everything put back", timeout: 10)
            try walk.until("no place, as before") { $0.span("sel") == nil }
            walk.shot("assistant-done-2-put-back")

            try ask(server.question("remember"), piece)
            try send(piece)
            try walk.need(walk.element(id: "ml-assistant-remember-write"), "the card of what is to be remembered", timeout: 15)
            walk.shot("assistant-done-3-remember")
            try walk.press(walk.element(id: "ml-assistant-remember-write"), "«Записать»")
            try walk.need(walk.said("Записано в мои наблюдения"), "the observation written")
            walk.shot("assistant-done-4-remembered")

            try piece.closePanel("ml-assistant")
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try piece.section("Мои наблюдения")
            try walk.need(walk.said("Если мелодия качается"), "the observation in the library", timeout: 10)
            walk.shot("observations-1-list")
            try walk.press(walk.button("Записать наблюдение"), "«Записать»")
            let field = walk.element(id: "ml-observation-field")
            try walk.press(field, "the observation's field")
            field.typeText("Уменьшённый аккорд тянет вверх")
            walk.shot("observations-2-write")
            try walk.press(walk.element(id: "ml-observation-save"), "the dialog's «Записать»")
            try walk.need(walk.said("Уменьшённый аккорд тянет вверх"), "the second observation in the list")
            walk.shot("observations-3-two")
        }
    }

    private func signedOut(_ look: ScreensLook) throws {
        try WorkedPiece.journey("assistant-signed-out", look, of: self) { piece in
            let walk = piece.walk
            try open(piece)
            try ask("Почему здесь ре-диез?", piece)
            try send(piece)
            let signIn = walk.element(id: "ml-assistant").buttons["Войти"]
            try walk.need(signIn, "the way to sign in", timeout: 15)
            walk.shot("assistant-signed-out-1")
            try walk.press(signIn, "«Войти»")
            try walk.need(walk.said("Впервые здесь?"), "the sign-in's window")
            walk.shot("assistant-signed-out-2-form")
            try walk.press(walk.button("Создать учётную запись"), "«Создать учётную запись»")
            try walk.need(walk.said("Уже есть учётная запись?"), "the window of a new account")
            walk.shot("assistant-signed-out-3-new-account")
            try walk.press(walk.button("Закрыть"), "the window's close")
            try walk.need(signIn, "the assistant as it was")
            try walk.need(walk.said("Почему здесь ре-диез?"), "the question kept, not sent")
        }
    }

    // MARK: - The steps

    private func open(_ piece: WorkedPiece) throws {
        try piece.walk.press(piece.walk.element(id: "ml-ask"), "«Спросить»")
        try piece.walk.need(piece.walk.element(id: "ml-assistant"), "the assistant's panel")
    }

    private func ask(_ question: String, _ piece: WorkedPiece) throws {
        let field = piece.walk.element(id: "ml-assistant-field")
        try piece.walk.press(field, "the question's field")
        field.typeText(question)
    }

    private func send(_ piece: WorkedPiece) throws {
        try piece.walk.press(piece.walk.element(id: "ml-assistant-send"), "«Отправить вопрос»")
    }

    /// The first question sent asks for the consent: `shown` on the card, then agreed to; the question waits in the field.
    private func agree(_ piece: WorkedPiece, _ shown: () -> Void) throws {
        try send(piece)
        try piece.walk.need(piece.walk.element(id: "ml-assistant-consent"), "the consent's card", timeout: 15)
        shown()
        try piece.walk.press(piece.walk.button("Согласиться"), "«Согласиться»")
        try piece.walk.need(piece.walk.element(id: "ml-assistant-field"), "the field with the question")
    }
}
