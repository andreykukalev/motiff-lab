import XCTest

@testable import MotiffLab

/// A question that asks the app to do something (ADR 0045, sections 2, 4 and 5): the piece does what music-core's tools
/// answered, the model hears that it is done and nothing of the app's state, the app's line stays with the question, and
/// nothing is done once the piece has closed.
@MainActor
final class AssistantActingTests: XCTestCase {
    /// The piece's side: notes what it was asked, and does it unless told not to.
    private final class Piece: AssistantActing {
        var asked: [String] = []
        var does = true
        /// What happens while it does it.
        var meanwhile: () async -> Void = {}

        func act(_ tool: String, _ action: JSONValue, for question: String) async -> Bool {
            asked.append(tool)
            await meanwhile()
            return does
        }

        func did(for question: String) -> Bool { does && !asked.isEmpty }

        func told(for question: String) -> SaidWords? {
            asked.isEmpty ? nil : SaidWords(shown: "Звучит на 60 %.", spoken: "Звучит на 60 %.")
        }
    }

    private let piece = Piece()
    private var fixture: AssistantFixture?
    private var opened: Int32?

    override func setUp() async throws {
        AssistantStub.answers = [:]
        AssistantStub.turns = []
        AssistantStub.begun = nil
    }

    override func tearDown() async throws {
        if let opened { MusicCore.close(piece: opened) }
        fixture?.remove()
        AssistantStub.answers = [:]
        AssistantStub.turns = []
        AssistantStub.begun = nil
    }

    private func start() async throws -> (AssistantFixture, AssistantAsk) {
        let made = await AssistantFixture.opened()
        fixture = made
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let open = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        opened = open.id
        return (made, AssistantAsk(piece: open.id, selection: nil, wholePiece: true, scope: "Вся пьеса", language: "ru",
                                   relay: AssistantFixture.relay(), acts: piece))
    }

    private let slower = Data(#"""
        {"kind": "toolCalls", "entry": {"kind": "toolCalls", "calls": [{"id": "c1", "name": "app.speed", "arguments": {"percent": 60, "change": null}}]}}
        """#.utf8)
    private let done = Data(#"""
        {"kind": "answer", "text": "[[done]]", "answer": {"said": "done", "lead": [], "more": [], "sources": [], "missing": [], "parts": [], "facts": [], "terms": []}}
        """#.utf8)

    func off_testWhatWasDoneStaysWithTheQuestion() async throws {
        let (fixture, ask) = try await start()
        AssistantStub.answers = ["status": AssistantFixture.ready]
        AssistantStub.turns = [slower, done]
        fixture.desk.question.text = "Помедленнее"
        await fixture.desk.send(about: ask)
        XCTAssertEqual(piece.asked, ["app.speed"])
        let exchange = try XCTUnwrap(fixture.conversations.current?.exchanges.first)
        XCTAssertEqual(exchange.done?.shown, "Звучит на 60 %.")
        XCTAssertEqual(exchange.reply?.isEmpty, true, "the app's line says everything")
        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept.first?.exchanges.first?.done, exchange.done, "kept with the conversation")
    }

    /// The connection lost after the piece did it: the question leaves the field, or sent again it would do it twice.
    func off_testAnAnswerLostAfterwardsDoesNotLeaveTheQuestionToBeSentAgain() async throws {
        let (fixture, ask) = try await start()
        AssistantStub.answers = ["status": AssistantFixture.ready]
        AssistantStub.turns = [slower]
        fixture.desk.question.text = "Помедленнее"
        await fixture.desk.send(about: ask)
        XCTAssertEqual(fixture.desk.question.text, "")
        XCTAssertNil(fixture.desk.standing)
        let exchange = try XCTUnwrap(fixture.conversations.current?.exchanges.first)
        XCTAssertNotNil(exchange.done)
        XCTAssertEqual(exchange.note, "mentor.offline")
        XCTAssertEqual(fixture.conversations.current?.history.last, .answered("[[done]]"), "the next question knows it was done")
    }

    /// Nothing was done, so nothing would be done twice: the question waits in the field as any without an answer.
    func off_testAnAnswerLostAfterNothingWasDoneLeavesTheQuestion() async throws {
        let (fixture, ask) = try await start()
        piece.does = false
        AssistantStub.answers = ["status": AssistantFixture.ready]
        AssistantStub.turns = [slower]
        fixture.desk.question.text = "Помедленнее"
        await fixture.desk.send(about: ask)
        XCTAssertEqual(piece.asked, ["app.speed"])
        XCTAssertEqual(fixture.desk.question.text, "Помедленнее")
        XCTAssertEqual(fixture.desk.standing, "mentor.offline")
        XCTAssertNil(fixture.conversations.current?.history.last { $0.text == "[[done]]" })
    }

    /// The panel closed once the piece did it: that stays with the question, which would do it twice from the field.
    func off_testClosingThePanelKeepsWhatWasDone() async throws {
        let (fixture, ask) = try await start()
        AssistantStub.answers = ["status": AssistantFixture.ready]
        AssistantStub.turns = [slower]
        AssistantStub.begun = Data()
        fixture.desk.question.text = "Помедленнее"
        let sending = Task { await fixture.desk.send(about: ask) }
        await until { fixture.desk.askedHere?.done != nil }
        XCTAssertEqual(fixture.desk.askedHere?.done?.shown, "Звучит на 60 %.", "told at once, not with the answer")
        // Until the turn after it is on its way: let go before, it would let the next test's go.
        await until { AssistantStub.asked.filter { $0 == "turn" }.count == 2 }
        fixture.desk.stop()
        AssistantStub.release.signal()
        await sending.value
        XCTAssertEqual(fixture.desk.question.text, "")
        let exchange = try XCTUnwrap(fixture.conversations.current?.exchanges.first)
        XCTAssertNotNil(exchange.done)
        XCTAssertEqual(exchange.note, RelayProblem.closed.note)
        XCTAssertEqual(fixture.conversations.current?.history.last, .answered("[[done]]"))
    }

    /// The same when it was still doing it: the notes and the cursor take a moment to go to a place.
    func off_testThePanelClosedWhileItIsDoneKeepsItToo() async throws {
        let (fixture, ask) = try await start()
        AssistantStub.answers = ["status": AssistantFixture.ready]
        AssistantStub.turns = [slower, done]
        piece.meanwhile = { fixture.desk.stop() }
        fixture.desk.question.text = "Помедленнее"
        await fixture.desk.send(about: ask)
        XCTAssertEqual(fixture.desk.question.text, "")
        XCTAssertEqual(fixture.conversations.current?.exchanges.map { $0.done?.shown }, ["Звучит на 60 %."])
        XCTAssertEqual(fixture.conversations.current?.history.last, .answered("[[done]]"))
    }

    /// A part of the answer is shown before the model calls for a card and for the action.
    private let partThenActs = AssistantEvents.stream(AssistantEvents.reply("answering", parts: 1), #"""
        {"kind": "toolCalls", "entry": {"kind": "toolCalls", "calls": [{"id": "c1", "name": "observation.offer", "arguments": {"text": "Бас стоит."}}, \#
        {"id": "c2", "name": "app.speed", "arguments": {"percent": 60, "change": null}}]}}
        """#)

    /// The same with parts of the answer shown: they stay, and so does the card, as the musician has left it since.
    func off_testThePanelClosedWhileItIsDoneKeepsTheShownPartsAndTheCard() async throws {
        let (fixture, ask) = try await start()
        AssistantStub.answers = ["status": AssistantFixture.ready]
        AssistantStub.turns = [partThenActs, done]
        piece.meanwhile = {
            fixture.desk.stop()
            XCTAssertFalse(Task.isCancelled, "begun, it goes to its end")
            guard let card = fixture.conversations.current?.exchanges.first?.observations?.first else { return XCTFail("no card") }
            fixture.assistant.observationCards.decline(card.text, on: card.id)
        }
        fixture.desk.question.text = "Запомни: бас стоит. И помедленнее"
        await fixture.desk.send(about: ask)
        XCTAssertEqual(piece.asked, ["app.speed"])
        XCTAssertEqual(fixture.desk.question.text, "")
        let exchanges = try XCTUnwrap(fixture.conversations.current?.exchanges)
        XCTAssertEqual(exchanges.map { $0.done?.shown }, ["Звучит на 60 %."], "with it «Спросить ещё раз» is not offered")
        XCTAssertEqual(exchanges.first?.reply?.parts.count, 1)
        XCTAssertEqual(exchanges.first?.note, RelayProblem.closed.note)
        XCTAssertEqual(exchanges.first?.observations?.map(\.text), ["Бас стоит."])
        XCTAssertEqual(exchanges.first?.observations?.map(\.state), [.declined])
        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept.first?.exchanges.map { $0.done?.shown }, ["Звучит на 60 %."], "in the file too")
    }

    /// Asks for an action, by `first` after a part of the answer, closes the panel while it is done, and then does `meanwhile`.
    private func stopped(_ fixture: AssistantFixture, _ ask: AssistantAsk, first: Data? = nil, _ meanwhile: @escaping () async -> Void) async {
        AssistantStub.answers = ["status": AssistantFixture.ready]
        AssistantStub.turns = [first ?? partThenActs, partThenActs, done]
        piece.meanwhile = { [piece] in
            piece.meanwhile = {}
            fixture.desk.stop()
            await meanwhile()
        }
        fixture.desk.question.text = "Запомни: бас стоит. И помедленнее"
        await fixture.desk.send(about: ask)
    }

    /// «Спросить ещё раз» and «Отправить вопрос» while the piece is still doing it: it is not done twice.
    func off_testAQuestionAskedAgainWhileItIsDoneDoesNotGoAgain() async throws {
        let (fixture, ask) = try await start()
        var again: Task<Void, Never>?
        await stopped(fixture, ask) {
            guard let kept = fixture.conversations.current?.exchanges.first else { return XCTFail("nothing kept") }
            fixture.desk.askAgain(kept)
            XCTAssertEqual(fixture.desk.question.text, kept.question)
            again = Task { await fixture.desk.send(about: ask) }
            await self.until { fixture.desk.asked != nil }
            XCTAssertEqual(fixture.desk.askedHere?.question, kept.question, "shown at once, while it waits")
            XCTAssertEqual(fixture.desk.phase, .sending)
        }
        await again?.value
        XCTAssertEqual(piece.asked, ["app.speed"], "once")
        XCTAssertEqual(AssistantStub.asked, ["status", "turn"], "it never went")
        XCTAssertNil(fixture.desk.asked)
        XCTAssertEqual(fixture.desk.phase, .idle)
        XCTAssertEqual(fixture.desk.question.text, "")
        XCTAssertEqual(fixture.conversations.current?.exchanges.map { $0.done?.shown }, ["Звучит на 60 %."])
    }

    /// A question that waits for the one before it stops as any other: with the panel it is back in the field, and with the
    /// piece it is kept in its conversation; it never goes by itself.
    func off_testAQuestionThatWaitsIsStoppedToo() async throws {
        let (fixture, ask) = try await start()
        for closes in [false, true] {
            piece.asked = []
            var waiting: Task<Void, Never>?
            await stopped(fixture, ask) {
                fixture.desk.question.text = "А здесь?"
                waiting = Task { await fixture.desk.send(about: ask) }
                await self.until { fixture.desk.asked != nil }
                if closes { fixture.desk.leave() } else { fixture.desk.stop() }
            }
            await waiting?.value
            XCTAssertNil(fixture.desk.asked)
            XCTAssertEqual(AssistantStub.asked, ["status", "turn"])
            XCTAssertEqual(fixture.desk.question.text, "А здесь?")
            XCTAssertEqual(fixture.conversations.current?.exchanges.contains { $0.question == "А здесь?" }, closes)
        }
    }

    /// Another question goes once the one before it is over, in one conversation with it whether a part of its answer was
    /// shown or not, and the assistant reads what was said till then.
    func off_testAnotherQuestionGoesAfterwards() async throws {
        let (fixture, ask) = try await start()
        for (count, first) in [partThenActs, slower].enumerated() {
            fixture.conversations.startNew()
            var waiting: Task<Void, Never>?
            await stopped(fixture, ask, first: first) {
                AssistantStub.turns = [self.done]
                fixture.desk.question.text = "А здесь?"
                waiting = Task { await fixture.desk.send(about: ask) }
                await self.until { fixture.desk.asked != nil }
            }
            await waiting?.value
            XCTAssertEqual(fixture.conversations.chats.count, count + 1)
            XCTAssertEqual(fixture.conversations.current?.exchanges.map(\.question), ["Запомни: бас стоит. И помедленнее", "А здесь?"])
            XCTAssertNotNil(fixture.conversations.current?.exchanges.first?.done)
            XCTAssertEqual(AssistantStub.sent.last?.text.contains("И помедленнее"), true)
            XCTAssertEqual(fixture.desk.question.text, "")
        }
    }

    /// Done and said before the panel closed: the same words sent after it ask for it once more, and go.
    func off_testTheSameQuestionAfterItsLineGoes() async throws {
        let (fixture, ask) = try await start()
        AssistantStub.answers = ["status": AssistantFixture.ready, "turn": (200, done)]
        AssistantStub.turns = [slower]
        AssistantStub.begun = Data()
        fixture.desk.question.text = "Помедленнее"
        let sending = Task { await fixture.desk.send(about: ask) }
        await until { AssistantStub.asked.filter { $0 == "turn" }.count == 2 }
        XCTAssertNotNil(fixture.desk.askedHere?.done)
        fixture.desk.stop()
        AssistantStub.begun = nil
        fixture.desk.question.text = "Помедленнее"
        await fixture.desk.send(about: ask)
        AssistantStub.release.signal()
        await sending.value
        XCTAssertEqual(fixture.conversations.current?.exchanges.map(\.note), [RelayProblem.closed.note, nil])
        XCTAssertNotNil(fixture.conversations.current?.exchanges.last?.reply)
        XCTAssertEqual(fixture.desk.question.text, "")
    }

    /// Refused by the piece, nothing was done: the question asked again stays in the field, and can be asked once more.
    func off_testAnActionRefusedAfterThePanelClosedTakesNoQuestionAway() async throws {
        let (fixture, ask) = try await start()
        piece.does = false
        await stopped(fixture, ask) {
            if let kept = fixture.conversations.current?.exchanges.first { fixture.desk.askAgain(kept) }
        }
        XCTAssertEqual(piece.asked, ["app.speed"])
        XCTAssertEqual(fixture.desk.question.text, "Запомни: бас стоит. И помедленнее")
        XCTAssertEqual(fixture.conversations.current?.exchanges.count, 1)
        XCTAssertNil(fixture.conversations.current?.exchanges.first?.done, "«Спросить ещё раз» stays")
    }

    /// Its conversation deleted meanwhile stays deleted, and «Вернуть» brings it back with what was done.
    func off_testAConversationDeletedWhileItIsDoneComesBackWithIt() async throws {
        let (fixture, ask) = try await start()
        await stopped(fixture, ask) {
            if let id = fixture.conversations.currentId { fixture.conversations.delete(id) }
        }
        XCTAssertEqual(fixture.conversations.chats, [])
        fixture.conversations.putBack()
        XCTAssertEqual(fixture.conversations.current?.exchanges.map { $0.done?.shown }, ["Звучит на 60 %."])
    }

    func off_testNothingIsDoneOnceThePieceHasClosed() async throws {
        let (fixture, ask) = try await start()
        AssistantStub.answers = ["status": AssistantFixture.ready, "turn": (200, slower)]
        AssistantStub.begun = Data()
        fixture.desk.question.text = "Помедленнее"
        let sending = Task { await fixture.desk.send(about: ask) }
        await until { AssistantStub.asked.contains("turn") }
        XCTAssertTrue(AssistantStub.asked.contains("turn"), "the model was being asked")
        fixture.desk.leave()
        AssistantStub.release.signal()
        await sending.value
        XCTAssertEqual(piece.asked, [])
    }

    // MARK: - What the model reads

    private func call(_ answer: String) throws -> AssistantActCall {
        try XCTUnwrap(AssistantActCall(try XCTUnwrap(JSONValue.parse(answer))))
    }

    func off_testTheModelReadsThatItIsDoneAndNotWhatTheAppWasToldToDo() throws {
        let speed = try call(#"{"tool": "app.speed", "kind": "act", "ok": true, "action": {"change": -10}}"#)
        XCTAssertEqual(speed.result(done: true, language: "ru"), JSONValue.parse(#"{"tool": "app.speed", "kind": "act", "ok": true}"#))
        let refused = speed.result(done: false, language: "ru")
        XCTAssertEqual(refused["ok"], .bool(false))
        XCTAssertEqual(refused["told"], .bool(true), "which a refusal of music-core's has not")
        XCTAssertNil(refused["refusal"]?.string?.rangeOfCharacter(from: .decimalDigits), "never the speed there is")
        XCTAssertNil(AssistantActCall(.object(["tool": .string("app.speed"), "kind": .string("act"), "ok": .bool(false), "refusal": .string("no")])))
    }
}
