import XCTest

@testable import MotiffLab

/// The musician's observations and the assistant (ADR 0045, section 7; canvas B-24h): every question carries them, read
/// from their one file; «Запомни это» puts a card under the answer, and only the musician's «Записать» writes it, in the
/// words of the field, and it can be taken back.
@MainActor
final class AssistantObservationTests: AssistantTestCase {
    private func ready(consent: Bool = true) async -> AssistantFixture {
        let fixture = await make(consent: consent)
        AssistantStub.answers = ["status": AssistantFixture.ready, "turn": (200, Data(AssistantStub.answer.utf8))]
        return fixture
    }

    private func ask(_ question: String, _ fixture: AssistantFixture, acts: AssistantActing? = nil) async throws {
        var about = try await aboutThePiece(language: "ru")
        about.acts = acts
        fixture.desk.question.text = question
        await fixture.desk.send(about: about)
    }

    /// The piece's side, which has done something for every question.
    private final class Done: AssistantActing {
        func act(_ tool: String, _ action: JSONValue, for question: String) async -> Bool { true }
        func did(for question: String) -> Bool { true }
        func told(for question: String) -> SaidWords? { SaidWords(shown: "Звучит.", spoken: "Звучит.") }
    }

    /// The model calls for the card.
    private let called = Data(#"""
        {"kind": "toolCalls", "entry": {"kind": "toolCalls", "calls": [{"id": "c1", "name": "observation.offer", "arguments": {"text": "Бас стоит."}}]}}
        """#.utf8)

    /// The observations' part of the context the last turn sent.
    private func sentPart() -> JSONValue? {
        AssistantStub.sent.last?["context"]?["layers"]?["musician"]?.items.first { $0["part"]?.string == "observations" }
    }

    private func written(_ fixture: AssistantFixture) async -> [String] {
        await fixture.observations.observations()?.observations.map(\.text) ?? []
    }

    /// The card «Запомни: бас стоит» opens, the model having called the tool.
    private func card(_ fixture: AssistantFixture) async throws -> AssistantObservationOffer {
        AssistantStub.turns = [
            called,
            Data(#"{"kind": "answer", "text": "[[done]]", "answer": {"said": "done", "lead": [], "more": [], "sources": [], "missing": [], "parts": [], "facts": [], "terms": []}}"#.utf8),
        ]
        try await ask("Запомни: бас стоит", fixture)
        XCTAssertNil(fixture.desk.standing)
        XCTAssertEqual(fixture.conversations.current?.exchanges.last?.reply?.said, .done)
        return try XCTUnwrap(fixture.conversations.current?.exchanges.last?.observations?.first)
    }

    private func now(_ id: String, _ fixture: AssistantFixture) -> AssistantObservationOffer? {
        fixture.conversations.observation(id)
    }

    // MARK: - In a question

    func off_testAQuestionCarriesTheObservationsReadAnew() async throws {
        let fixture = await ready()
        try await ask("Что здесь?", fixture)
        XCTAssertEqual(sentPart()?["state"]?.string, "none")
        _ = await fixture.observations.add("Секста вверх светлее")
        try await ask("А здесь?", fixture)
        XCTAssertEqual(sentPart()?["items"]?.items.map { $0["text"]?.string }, ["Секста вверх светлее"])
    }

    func off_testAFileThatCannotBeReadStopsNoQuestion() async throws {
        let fixture = await ready()
        try FileManager.default.createDirectory(at: fixture.folder, withIntermediateDirectories: true)
        for damaged in [Data([0xFF, 0xFE, 0x00]), Data("{".utf8)] {
            try damaged.write(to: fixture.folder.appendingPathComponent(ObservationsRecord.fileName))
            try await ask("Что здесь?", fixture)
            XCTAssertNil(fixture.desk.standing)
            XCTAssertEqual(sentPart()?["state"]?.string, "none")
        }
        XCTAssertEqual(fixture.conversations.current?.exchanges.count, 2)
    }

    func off_testNothingGoesWithoutTheConsent() async throws {
        let fixture = await ready(consent: false)
        _ = await fixture.observations.add("Секста вверх светлее")
        try await ask("Что здесь?", fixture)
        XCTAssertEqual(fixture.desk.standing, "mentor.noConsent")
        XCTAssertEqual(AssistantStub.sent, [])
    }

    // MARK: - The card

    func off_testNothingIsWrittenBeforeTheMusicianSaysSo() async throws {
        let fixture = await ready()
        let offer = try await card(fixture)
        XCTAssertEqual(offer.text, "Бас стоит.")
        XCTAssertEqual(offer.state, .offered)
        fixture.assistant.observationCards.keep("Бас стоит на ля.", on: offer.id)
        fixture.desk.leave()
        var there = await written(fixture)
        XCTAssertEqual(there, [], "the panel and the piece closed")

        let reopened = AssistantController(store: fixture.store, consent: fixture.assistant.consent, observations: { fixture.observations })
        await reopened.conversations.load(piece: "p1")
        XCTAssertEqual(reopened.conversations.observation(offer.id)?.text, "Бас стоит на ля.", "the card is there again, with the words corrected")
        reopened.observationCards.decline("Бас стоит на ля.", on: offer.id)
        XCTAssertEqual(reopened.conversations.observation(offer.id)?.state, .declined)
        there = await written(fixture)
        XCTAssertEqual(there, [])
    }

    func off_testTheWordsOfTheFieldAreWrittenOnceAndTakenBack() async throws {
        let fixture = await ready()
        let cards = fixture.assistant.observationCards
        let offer = try await card(fixture)
        async let first: Void = cards.write(" Бас стоит на ля. ", on: offer.id)
        async let second: Void = cards.write(" Бас стоит на ля. ", on: offer.id)
        _ = await (first, second)
        await cards.write("Бас стоит.", on: offer.id)
        var there = await written(fixture)
        XCTAssertEqual(there, ["Бас стоит на ля."])
        cards.keep("Другое", on: offer.id)
        cards.decline("Другое", on: offer.id)
        XCTAssertEqual(now(offer.id, fixture)?.text, "Бас стоит на ля.", "written, the field has no more say")

        await cards.takeBack(offer.id)
        there = await written(fixture)
        XCTAssertEqual(there, [])
        XCTAssertEqual(now(offer.id, fixture), AssistantObservationOffer(id: offer.id, text: "Бас стоит на ля."))
        await cards.write("Бас стоит.", on: offer.id)
        there = await written(fixture)
        XCTAssertEqual(there, ["Бас стоит."])
    }

    func off_testWordsThatCannotBeKeptStayOnTheCard() async throws {
        let fixture = await ready()
        let cards = fixture.assistant.observationCards
        let offer = try await card(fixture)
        await cards.write(" \n ", on: offer.id)
        XCTAssertEqual(now(offer.id, fixture)?.state, .offered, "no words are no observation")
        let damaged = Data([0xFF, 0xFE, 0x00])
        let file = fixture.folder.appendingPathComponent(ObservationsRecord.fileName)
        try FileManager.default.createDirectory(at: fixture.folder, withIntermediateDirectories: true)
        try damaged.write(to: file)
        await cards.write("Бас стоит на ля.", on: offer.id)
        XCTAssertEqual(cards.failures[offer.id]?.problem, .notWritten)
        let first = cards.failures[offer.id]?.id
        await cards.write("Бас стоит на ля.", on: offer.id)
        XCTAssertNotNil(cards.failures[offer.id])
        XCTAssertNotEqual(cards.failures[offer.id]?.id, first, "said again")
        XCTAssertEqual(now(offer.id, fixture), AssistantObservationOffer(id: offer.id, text: "Бас стоит на ля."))
        XCTAssertEqual(try Data(contentsOf: file), damaged)
        XCTAssertEqual(cards.busy, [])
    }

    /// E-observations-11: what the musician did in the library meanwhile is never undone by the card.
    func off_testAnObservationChangedInTheLibraryStaysThere() async throws {
        let fixture = await ready()
        let cards = fixture.assistant.observationCards
        let offer = try await card(fixture)
        await cards.write(offer.text, on: offer.id)
        guard case .written(let id)? = now(offer.id, fixture)?.state else { return XCTFail("not written") }
        _ = await fixture.observations.edit(id, "Бас стоит, а мелодия нет.")
        await cards.takeBack(offer.id)
        XCTAssertEqual(cards.failures[offer.id]?.problem, .changedSince)
        XCTAssertEqual(now(offer.id, fixture)?.state, .written(id: id))
        let there = await written(fixture)
        XCTAssertEqual(there, ["Бас стоит, а мелодия нет."])

        _ = await fixture.observations.delete(id)
        await cards.takeBack(offer.id)
        XCTAssertNil(cards.failures[offer.id])
        XCTAssertEqual(now(offer.id, fixture)?.state, .offered, "deleted there, there is nothing to take back")
    }

    /// The app did something for the question and the answer was then lost: the question is not asked again, so its card
    /// stays; with nothing done it is, and brings its card again.
    func off_testAnAnswerLostAfterwardsLeavesTheCardWhereTheQuestionStays() async throws {
        let fixture = await ready()
        AssistantStub.answers = ["status": AssistantFixture.ready]
        AssistantStub.turns = [called]
        try await ask("Запомни: бас стоит", fixture)
        XCTAssertEqual(fixture.desk.question.text, "Запомни: бас стоит")
        XCTAssertNil(fixture.conversations.current)

        AssistantStub.turns = [called]
        try await ask("Запомни: бас стоит", fixture, acts: Done())
        let exchange = try XCTUnwrap(fixture.conversations.current?.exchanges.first)
        XCTAssertEqual(exchange.note, "mentor.offline")
        XCTAssertEqual(exchange.observations?.map(\.text), ["Бас стоит."])
    }

    /// The panel closed while the answer grows: its card stays with the parts shown.
    func off_testAnAnswerClosedMidwayKeepsItsCard() async throws {
        let fixture = await ready()
        AssistantStub.turns = [called]
        AssistantStub.begun = AssistantEvents.stream(AssistantEvents.reply("answering", parts: 1))
        let asking = Task { try await ask("Запомни: бас стоит", fixture) }
        await until { fixture.desk.askedHere?.reply != nil }
        fixture.desk.stop()
        AssistantStub.release.signal()
        try await asking.value
        let exchange = try XCTUnwrap(fixture.conversations.current?.exchanges.first)
        XCTAssertEqual(exchange.reply?.parts.count, 1)
        XCTAssertEqual(exchange.observations?.map(\.text), ["Бас стоит."])
    }

    /// «Вернуть» after the conversation was deleted brings the card back as it was left.
    func off_testACardWrittenInAConversationBeingDeletedComesBackWritten() async throws {
        let fixture = await ready()
        let offer = try await card(fixture)
        let writing = Task { await fixture.assistant.observationCards.write(offer.text, on: offer.id) }
        for _ in 0..<500 where fixture.assistant.observationCards.busy.isEmpty { await Task.yield() }
        fixture.conversations.delete(try XCTUnwrap(fixture.conversations.currentId))
        await writing.value
        fixture.conversations.putBack()
        guard case .written? = now(offer.id, fixture)?.state else { return XCTFail("offered again") }
    }

    /// A refused call puts no card.
    func off_testOnlyWhatMusicCoreAllowedIsOffered() {
        func words(_ content: String) -> String? { JSONValue.parse(content).flatMap(AssistantObservationOffer.words(in:)) }
        XCTAssertEqual(words(#"{"tool": "observation.offer", "kind": "offer", "ok": true, "action": {"text": "Бас стоит."}}"#), "Бас стоит.")
        XCTAssertNil(words(#"{"tool": "observation.offer", "kind": "offer", "ok": false, "refusal": "The musician did not ask."}"#))
        XCTAssertNil(words(#"{"tool": "mark.label", "kind": "mark", "ok": true, "action": {"text": "Бас стоит."}}"#))
    }
}
