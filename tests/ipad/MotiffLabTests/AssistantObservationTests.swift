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

    private func ask(_ question: String, _ fixture: AssistantFixture) async throws {
        fixture.desk.question.text = question
        await fixture.desk.send(about: try await aboutThePiece(language: "ru"))
    }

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
            Data(#"{"kind": "toolCalls", "entry": {"kind": "toolCalls", "calls": [{"id": "c1", "name": "observation.offer", "arguments": {"text": "Бас стоит."}}]}}"#.utf8),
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

    func testAQuestionCarriesTheObservationsReadAnew() async throws {
        let fixture = await ready()
        try await ask("Что здесь?", fixture)
        XCTAssertEqual(sentPart()?["state"]?.string, "none")
        _ = await fixture.observations.add("Секста вверх светлее")
        try await ask("А здесь?", fixture)
        XCTAssertEqual(sentPart()?["items"]?.items.map { $0["text"]?.string }, ["Секста вверх светлее"])
    }

    func testAFileThatCannotBeReadStopsNoQuestion() async throws {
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

    func testNothingGoesWithoutTheConsent() async throws {
        let fixture = await ready(consent: false)
        _ = await fixture.observations.add("Секста вверх светлее")
        try await ask("Что здесь?", fixture)
        XCTAssertEqual(fixture.desk.standing, "mentor.noConsent")
        XCTAssertEqual(AssistantStub.sent, [])
    }

    // MARK: - The card

    func testNothingIsWrittenBeforeTheMusicianSaysSo() async throws {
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

    func testTheWordsOfTheFieldAreWrittenOnceAndTakenBack() async throws {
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

    func testWordsThatCannotBeKeptStayOnTheCard() async throws {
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
        XCTAssertEqual(cards.problems[offer.id], "polkaLibrary.observations.notSaved")
        XCTAssertEqual(now(offer.id, fixture), AssistantObservationOffer(id: offer.id, text: "Бас стоит на ля."))
        XCTAssertEqual(try Data(contentsOf: file), damaged)
        XCTAssertEqual(cards.busy, [])
    }

    /// E-observations-11: what the musician did in the library meanwhile is never undone by the card.
    func testAnObservationChangedInTheLibraryStaysThere() async throws {
        let fixture = await ready()
        let cards = fixture.assistant.observationCards
        let offer = try await card(fixture)
        await cards.write(offer.text, on: offer.id)
        guard case .written(let id)? = now(offer.id, fixture)?.state else { return XCTFail("not written") }
        _ = await fixture.observations.edit(id, "Бас стоит, а мелодия нет.")
        await cards.takeBack(offer.id)
        XCTAssertEqual(cards.problems[offer.id], "polkaPiece.assistant.remember.changed")
        XCTAssertEqual(now(offer.id, fixture)?.state, .written(id: id))
        let there = await written(fixture)
        XCTAssertEqual(there, ["Бас стоит, а мелодия нет."])

        _ = await fixture.observations.delete(id)
        await cards.takeBack(offer.id)
        XCTAssertNil(cards.problems[offer.id])
        XCTAssertEqual(now(offer.id, fixture)?.state, .offered, "deleted there, there is nothing to take back")
    }

    /// A refused call puts no card, and the same words twice one.
    func testOnlyWhatMusicCoreAllowedIsOffered() {
        func result(_ content: String) -> AssistantToolOutcome {
            AssistantToolOutcome(id: UUID().uuidString, name: "observation.offer", content: JSONValue.parse(content) ?? .null)
        }
        let offered = result(#"{"tool": "observation.offer", "kind": "offer", "ok": true, "action": {"text": "Бас стоит."}}"#)
        let refused = result(#"{"tool": "observation.offer", "kind": "offer", "ok": false, "refusal": "The musician did not ask."}"#)
        let chat = AssistantChat(id: "c", started: Date(), updated: Date()).asking("Запомни: бас стоит").resulted([refused, offered, offered])
        XCTAssertEqual(AssistantObservationOffer.offers(in: chat).map(\.text), ["Бас стоит."])
    }
}
