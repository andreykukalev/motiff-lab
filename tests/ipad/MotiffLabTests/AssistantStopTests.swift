import XCTest

@testable import MotiffLab

/// What stands beside an answer on its way in the assistant's panel (1.33): «Остановить», the next question written meanwhile, an
/// error that came with the panel closed, and the questions the app answers itself.
final class AssistantStopTests: AssistantTestCase {
    // MARK: - «Остановить» (E-assistant-26)

    func testAnAnswerStoppedKeepsWhatIsWritten() async throws {
        let fixture = await make()
        let desk = fixture.desk
        let sending = try await begun(desk)
        desk.question.text = "And then?"
        desk.stop()
        XCTAssertNil(desk.asked)
        XCTAssertEqual(desk.phase, .idle)
        XCTAssertNil(desk.standing)
        await sending.value
        for _ in 0..<500 where !AssistantStub.stopped { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(AssistantStub.stopped, "the model is stopped too")
        letGo()
        let kept = fixture.conversations.current?.exchanges
        XCTAssertEqual(kept?.map { $0.reply?.parts.count }, [1])
        XCTAssertEqual(kept?.first?.note.map(AssistantBrokenOff.line), "padAssistant.brokenOff.stopped")
        XCTAssertEqual(desk.question.text, "And then?")
    }

    func testAQuestionStoppedBeforeItsAnswerIsBackInTheField() async throws {
        let fixture = await make()
        let sending = try await held("Why?", fixture.desk, try await aboutThePiece())
        XCTAssertEqual(fixture.desk.question.text, "")
        fixture.desk.stop()
        letGo()
        await sending.value
        XCTAssertEqual(fixture.desk.question.text, "Why?")
        XCTAssertNil(fixture.desk.standing)
        XCTAssertEqual(fixture.conversations.chats, [])
        XCTAssertNil(fixture.conversations.currentId)
    }

    /// E-assistant-27: with the next question written meanwhile, the one that got no answer is kept to be asked again.
    func testAQuestionWithNoAnswerDoesNotTakeTheFieldFromTheNextOne() async throws {
        let fixture = await make()
        let desk = fixture.desk
        let sending = try await held("Why?", desk, try await aboutThePiece())
        desk.question.text = "And then?"
        AssistantStub.answers["turn"] = (200, Data(#"{"kind": "unanswered", "reason": "timeout"}"#.utf8))
        letGo()
        await sending.value
        XCTAssertEqual(desk.question.text, "And then?")
        XCTAssertEqual(fixture.conversations.current?.exchanges.map(\.question), ["Why?"])
        XCTAssertEqual(fixture.conversations.current?.exchanges.map(\.note), ["mentor.reason.timeout"])
        XCTAssertNil(desk.standing, "its own card says it")
    }

    /// E-assistant-28 (#1462): an error that came with the panel closed is there as it opens; what the API's word takes back is not.
    func testAnErrorIsStillSaidAsThePanelOpens() async throws {
        let desk = await make().desk
        let ask = try await aboutThePiece()
        AssistantStub.answers = ["status": status(), "turn": (503, Data())]
        desk.question.text = "Why?"
        await desk.send(about: ask)
        await desk.opened(ask.relay)
        XCTAssertEqual(desk.standing, "padAssistant.serverError")
        await desk.check(ask.relay)
        XCTAssertNil(desk.standing, "looked again by the musician")

        AssistantStub.answers = ["status": status(), "turn": (200, Data(#"{"kind": "unanswered", "reason": "keyRefused"}"#.utf8))]
        await desk.send(about: ask)
        await desk.opened(ask.relay)
        XCTAssertEqual(desk.standing, "mentor.reason.keyRefused", "the API's status knows nothing of it")
        await desk.accountChanged(ask.relay)
        XCTAssertNil(desk.standing, "another key or model was chosen")

        AssistantStub.answers = [:]
        await desk.send(about: ask)
        XCTAssertEqual(desk.standing, "mentor.offline")
        AssistantStub.answers = ["status": status()]
        await desk.opened(ask.relay)
        XCTAssertNil(desk.standing, "the network is back")
        XCTAssertEqual(desk.question.text, "Why?")
    }

    /// The same of a gate, as long as it is one: the consent is known here alone, Pro by the API.
    func testAGateIsStillSaidAsThePanelOpens() async throws {
        let desk = await make(consent: false).desk
        let ask = try await aboutThePiece()
        AssistantStub.answers = ["status": status(pro: false)]
        desk.question.text = "Why?"
        await desk.send(about: ask)
        await desk.opened(ask.relay)
        XCTAssertEqual(desk.standing, "mentor.pro")
        AssistantStub.answers = ["status": status()]
        await desk.opened(ask.relay)
        XCTAssertNil(desk.standing, "bought meanwhile")
        await desk.send(about: ask)
        await desk.opened(ask.relay)
        XCTAssertEqual(desk.standing, "mentor.noConsent")
        await desk.accountChanged(ask.relay)
        XCTAssertNil(desk.standing)
    }

    /// Taken back while the API was being asked, an error does not come back with its word.
    func testAnErrorTakenBackMeanwhileStaysGone() async throws {
        let desk = await make().desk
        let ask = try await aboutThePiece()
        AssistantStub.answers = ["status": status(), "turn": (503, Data())]
        desk.question.text = "Why?"
        await desk.send(about: ask)
        XCTAssertEqual(desk.standing, "padAssistant.serverError")
        let relay = ask.relay
        await desk.opened(AssistantRelay(session: relay.session, request: { path in
            await desk.notNow()
            return await relay.request(path)
        }))
        XCTAssertNil(desk.standing)
    }

    // MARK: - Ready questions (#1181)

    /// Answered by the app about the whole piece: with no network, nobody signed in and nothing sent, and it joins no conversation;
    /// what is written in the field stays.
    func testAReadyQuestionIsAnsweredWithNothingSentAndInNoConversation() async throws {
        let fixture = await make(consent: false)
        let desk = fixture.desk
        let ready = fixture.assistant.ready
        await desk.opened(AssistantFixture.relay())
        XCTAssertEqual(desk.standing, "mentor.offline")
        AssistantStub.asked = []
        desk.question.text = "Why?"
        XCTAssertFalse(ready.isRead)
        let piece = try await aboutThePiece().piece
        await ready.read(piece, about: [], scope: "The whole piece")
        XCTAssertTrue(ready.isRead)
        let question = try XCTUnwrap(ready.listed.first)
        XCTAssertEqual(ready.answer(question.id), question.answer)
        XCTAssertEqual(ready.answered?.exchange.question, question.question)
        XCTAssertEqual(ready.answered?.exchange.reply, question.answer)
        XCTAssertFalse(question.answer.lead.isEmpty)
        XCTAssertEqual(fixture.conversations.chats, [])
        XCTAssertNil(fixture.conversations.currentId)
        XCTAssertEqual(AssistantStub.asked, [])
        XCTAssertEqual(desk.question.text, "Why?")

        await ready.read(piece, about: [], scope: "The whole piece")
        XCTAssertNotNil(ready.answered, "read anew about the same, it stays open")
        await ready.read(try await aboutThePiece(language: "ru").piece, about: [], scope: "The whole piece")
        XCTAssertNil(ready.answered, "the same question has another answer now")
        await ready.read(piece, about: [], scope: "The whole piece")
        XCTAssertNotNil(ready.answer(question.id))
        await ready.read(piece, about: [0..<1920], scope: "1")
        XCTAssertNil(ready.answered, "the question is about another place now")
    }

    /// «Обсудить»: a new conversation each time, but not a second one with nothing asked in the first.
    func testAnAnswerDiscussedBeginsAConversation() async throws {
        let fixture = await make()
        let (ready, conversations) = (fixture.assistant.ready, fixture.conversations)
        await ready.read(try await aboutThePiece().piece, about: [], scope: "The whole piece")
        let question = try XCTUnwrap(ready.listed.first)
        _ = ready.answer(question.id)
        let answered = try XCTUnwrap(ready.answered)
        conversations.join(AssistantExchange(id: "before", question: "Before?", scope: ""), to: conversations.asking(), answer: "Yes.")

        conversations.discuss(answered.exchange, answer: answered.text)
        let begun = try XCTUnwrap(conversations.current)
        XCTAssertEqual(begun.exchanges.map(\.question), [question.question])
        XCTAssertEqual(begun.history.map(\.text), [question.question, question.text], "a later question goes on from it")
        XCTAssertEqual(conversations.chats.count, 2)

        conversations.startNew()
        conversations.discuss(answered.exchange, answer: answered.text)
        XCTAssertEqual(conversations.currentId, begun.id)
        XCTAssertEqual(conversations.chats.count, 2)

        conversations.join(AssistantExchange(id: "after", question: "Why?", scope: ""), to: begun, answer: "So.")
        conversations.discuss(answered.exchange, answer: answered.text)
        XCTAssertNotEqual(conversations.currentId, begun.id)
        XCTAssertEqual(conversations.chats.count, 3)
    }

    /// The ready answers the first time in a piece, then the part open last.
    func testThePanelOpensOnThePartOpenLastInThePiece() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "tabs-\(UUID().uuidString)"))
        let tabs = AssistantTabs(piece: "one", defaults: defaults)
        XCTAssertEqual(tabs.open, .ready)
        tabs.show(.talk)
        XCTAssertEqual(AssistantTabs(piece: "one", defaults: defaults).open, .talk)
        XCTAssertEqual(AssistantTabs(piece: "two", defaults: defaults).open, .ready)
    }
}
