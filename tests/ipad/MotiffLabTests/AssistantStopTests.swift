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

    /// Answered by the app about the whole piece: with no network, nobody signed in and nothing sent; what is written in the
    /// field stays.
    func testAReadyQuestionIsAnsweredWithNothingSent() async throws {
        let fixture = await make(consent: false)
        let desk = fixture.desk
        let ready = fixture.assistant.ready
        await desk.opened(AssistantFixture.relay())
        XCTAssertEqual(desk.standing, "mentor.offline")
        AssistantStub.asked = []
        desk.question.text = "Why?"
        await ready.read(try await aboutThePiece().piece, about: nil, scope: "The whole piece")
        let question = try XCTUnwrap(ready.listed.first)
        let id = desk.answer(question, about: ready.scope)
        let kept = try XCTUnwrap(fixture.conversations.current?.exchanges.first)
        XCTAssertEqual(kept.id, id)
        XCTAssertEqual(kept.question, question.question)
        XCTAssertEqual(kept.reply, question.answer)
        XCTAssertFalse(question.answer.lead.isEmpty)
        XCTAssertEqual(fixture.conversations.current?.history.map(\.text), [question.question, question.text], "a later question goes on from it")
        XCTAssertEqual(AssistantStub.asked, [])
        XCTAssertEqual(desk.question.text, "Why?")
        XCTAssertEqual(desk.standing, "mentor.offline", "still said over the field")
    }

    func testAReadyQuestionWaitsForTheOneOnItsWay() async throws {
        let fixture = await make()
        let desk = fixture.desk
        let ask = try await aboutThePiece()
        await fixture.assistant.ready.read(ask.piece, about: nil, scope: ask.scope)
        let question = try XCTUnwrap(fixture.assistant.ready.listed.first)
        let sending = try await held("Why?", desk, ask)
        XCTAssertNil(desk.answer(question, about: ask.scope))
        letGo()
        await sending.value
        XCTAssertNotNil(desk.answer(question, about: ask.scope))
        XCTAssertEqual(fixture.conversations.current?.exchanges.count, 2)
    }
}
