import Combine
import XCTest

@testable import MotiffLab

/// The assistant's panel in the open piece (brief 4.14.6): what stands in the way comes in its order, the question stays in
/// the field in every one of them and is never sent by itself, and an answer finds its conversation wherever the
/// musician is by then. Over the music-core of the tests and a pretend API (`AssistantStub`), no network.
@MainActor
final class AssistantDeskTests: AssistantTestCase {
    private func status(configured: Bool = true, allowed: Bool = true, pro: Bool = true, left: Int = 5) -> (Int, Data) {
        (200, Data(#"{"configured": \#(configured), "allowed": \#(allowed), "pro": \#(pro), "left": \#(left)}"#.utf8))
    }

    private let answer = (200, Data(AssistantStub.answer.utf8))

    /// Signing in, then Pro, then the consent; each keeps the question and sends nothing, and none sends it once passed.
    func testTheGatesComeInTheirOrderAndKeepTheQuestion() async throws {
        let fixture = await make(consent: false)
        let desk = fixture.desk
        let ask = try await aboutThePiece()
        var signedOut = ask
        signedOut.relay = AssistantFixture.signedOut
        desk.question.text = "Why? "

        await desk.send(about: signedOut)
        XCTAssertEqual(desk.standing, "mentor.signIn")

        AssistantStub.answers = ["status": status(pro: false), "turn": answer]
        await desk.opened(ask.relay)
        XCTAssertNil(desk.standing, "signed in: back at the question, Pro is asked for once it is sent")
        await desk.send(about: ask)
        XCTAssertEqual(desk.standing, "mentor.pro", "before the consent")

        AssistantStub.answers = ["status": status(), "turn": answer]
        await desk.send(about: ask)
        XCTAssertEqual(desk.standing, "mentor.noConsent")
        await desk.agree()
        XCTAssertNil(desk.standing, "back at the question")
        XCTAssertEqual(desk.question.text, "Why?", "kept through all three")
        XCTAssertEqual(AssistantStub.asked, ["status"], "nothing went, nor did agreeing send it")
        XCTAssertEqual(fixture.conversations.chats, [], "and no conversation began")

        await desk.send(about: ask)
        XCTAssertNil(desk.standing)
        XCTAssertEqual(desk.question.text, "", "answered, it leaves the field")
        XCTAssertEqual(fixture.conversations.current?.exchanges.map(\.question), ["Why?"])
        XCTAssertNotNil(fixture.conversations.current?.exchanges.first?.reply)
    }

    func testNotNowKeepsTheQuestionAndGivesNoConsent() async throws {
        let fixture = await make(consent: false)
        AssistantStub.answers = ["status": status(), "turn": answer]
        fixture.desk.question.text = "Why?"
        await fixture.desk.send(about: try await aboutThePiece())
        fixture.desk.notNow()
        XCTAssertNil(fixture.desk.standing)
        XCTAssertFalse(fixture.assistant.consent.isGiven)
        XCTAssertEqual(fixture.desk.question.text, "Why?")
    }

    /// Every state after the gates: said, with the question in the field.
    func testEveryStateKeepsTheQuestion() async throws {
        let fixture = await make()
        let desk = fixture.desk
        let ask = try await aboutThePiece()
        func refused(_ status: Int, _ code: String) -> (Int, Data) { (status, Data(#"{"code": "\#(code)"}"#.utf8)) }
        let unanswered = (200, Data(#"{"kind": "unanswered", "reason": "timeout"}"#.utf8))
        let states: [(answers: [String: (Int, Data)], note: String)] = [
            (["status": status(allowed: false)], "mentor.notAllowed"),
            (["status": status(left: 0)], "mentor.dailyCap"),
            (["status": status(configured: false)], "mentor.notConfigured"),
            ([:], "mentor.offline"),
            (["status": status()], "mentor.offline"),
            (["status": status(), "turn": (503, Data())], "padAssistant.serverError"),
            (["status": status(), "turn": refused(429, "dailyCap")], "mentor.dailyCap"),
            (["status": status(), "turn": refused(400, "consent")], "mentor.outdated"),
            (["status": status(), "turn": unanswered], "mentor.reason.timeout"),
        ]
        desk.question.text = "Why?"
        for state in states {
            AssistantStub.answers = state.answers
            await desk.send(about: ask)
            XCTAssertEqual(desk.standing, state.note)
            XCTAssertEqual(desk.question.text, "Why?", state.note)
            XCTAssertNil(desk.asked, state.note)
            XCTAssertEqual(desk.phase, .idle, state.note)
            XCTAssertEqual(fixture.conversations.chats, [], state.note)
            XCTAssertNil(fixture.conversations.currentId, state.note)
        }
    }

    /// An expired sign-in keeps the player's name, so the same player signed in again is told by both; the field is back at
    /// once, before the API answers.
    func testTheSamePlayerSignedInAgainIsBackAtTheQuestion() async throws {
        XCTAssertEqual(PolkaAssistantPanel.signedIn("Anna", expired: false), "Anna")
        XCTAssertNil(PolkaAssistantPanel.signedIn("Anna", expired: true))
        XCTAssertNil(PolkaAssistantPanel.signedIn(nil, expired: false))
        let fixture = await make()
        let desk = fixture.desk
        var ask = try await aboutThePiece()
        ask.relay = AssistantFixture.signedOut
        desk.question.text = "Why?"
        await desk.send(about: ask)
        XCTAssertEqual(desk.standing, "mentor.signIn")
        var whileAsked: String? = "not asked"
        await desk.opened(AssistantRelay(session: .shared, request: { _ in whileAsked = await desk.standing; return nil }))
        XCTAssertNil(whileAsked, "the card is gone before the API has answered")
        XCTAssertEqual(desk.question.text, "Why?")
    }

    /// E-assistant-12: with nothing asked yet, no gate stands in the panel; no network and a used-up day are said at once.
    func testThePanelOpensOnItsFieldWhateverTheGates() async {
        let fixture = await make(consent: false)
        let desk = fixture.desk
        await desk.opened(AssistantFixture.signedOut)
        XCTAssertNil(desk.standing)
        XCTAssertEqual(desk.hasPro, false, "«Pro» is said beside the title")
        AssistantStub.answers = ["status": status(pro: false)]
        await desk.opened(AssistantFixture.relay())
        XCTAssertNil(desk.standing)
        AssistantStub.answers = [:]
        await desk.opened(AssistantFixture.relay())
        XCTAssertEqual(desk.standing, "mentor.offline")
        AssistantStub.answers = ["status": status(left: 0)]
        await desk.check(AssistantFixture.relay())
        XCTAssertEqual(desk.standing, "mentor.dailyCap")
        AssistantStub.answers = ["status": status()]
        await desk.check(AssistantFixture.relay())
        XCTAssertNil(desk.standing)
        XCTAssertEqual(desk.hasPro, true)
        XCTAssertFalse(desk.checking)
    }

    func testOnlyAWrittenQuestionOfAThousandCharactersGoes() async throws {
        let fixture = await make()
        let question = fixture.desk.question
        AssistantStub.answers = ["status": status(), "turn": answer]
        let ask = try await aboutThePiece()
        for unsent in ["", " \n ", String(repeating: "я", count: AssistantQuestion.longest + 1)] {
            question.text = unsent
            XCTAssertFalse(question.mayGo)
            await fixture.desk.send(about: ask)
            XCTAssertEqual(question.text, unsent)
        }
        XCTAssertEqual(AssistantStub.asked, [])
        question.text = " " + String(repeating: "я", count: AssistantQuestion.longest) + "\n"
        XCTAssertTrue(question.mayGo, "the space around it is not sent")
    }

    /// What was wrong with a place is not said of the next one.
    func testAnotherPlaceTakesAwayWhatWasSaidOfTheLast() async throws {
        let fixture = await make()
        let desk = fixture.desk
        AssistantStub.answers = ["status": status(), "turn": answer]
        let long = ScoreSelection(onset: 0, end: 200_000, firstBar: 1, lastBar: 100)
        var ask = try await aboutThePiece()
        ask.selection = long
        ask.wholePiece = false
        desk.question.text = "Why?"
        await desk.send(about: ask)
        XCTAssertEqual(desk.standing, "mentor.tooManyBars")
        desk.choose(wholePiece: true, selection: long)
        XCTAssertTrue(desk.scope.isWholePiece(long))
        XCTAssertNil(desk.standing)
        XCTAssertEqual(desk.question.text, "Why?")
    }

    // MARK: - An answer on its way

    /// Sends `question` and waits until the model is being asked; the task ends once the answer, let go by
    /// `letGo`, has been taken.
    private func held(_ question: String, _ desk: AssistantDesk, _ ask: AssistantAsk) async throws -> Task<Void, Never> {
        AssistantStub.answers = ["status": status(), "turn": answer]
        AssistantStub.begun = Data()
        desk.question.text = question
        let sending = Task { await desk.send(about: ask) }
        for _ in 0..<500 where !AssistantStub.asked.contains("turn") { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(AssistantStub.asked.contains("turn"), "the question is on its way")
        return sending
    }

    private func letGo() {
        AssistantStub.release.signal()
    }

    /// E-assistant-1: another conversation opened meanwhile does not show the question, and its answer joins its own
    /// without pulling the panel back there. What is written meanwhile stays.
    func testAQuestionOnItsWayStaysWithItsConversation() async throws {
        let fixture = await make()
        let desk = fixture.desk
        let sending = try await held("Why?", desk, try await aboutThePiece())
        XCTAssertEqual(desk.askedHere?.question, "Why?")
        XCTAssertEqual(desk.phase, .answering)
        let asked = try XCTUnwrap(fixture.conversations.currentId, "the new conversation is named from its first question")
        fixture.conversations.startNew()
        XCTAssertNil(desk.askedHere)
        XCTAssertNotNil(desk.asked, "one at a time")
        desk.question.text = "And then?"
        letGo()
        await sending.value
        XCTAssertNil(fixture.conversations.currentId, "the musician stays in the new conversation")
        XCTAssertEqual(fixture.conversations.chats.first { $0.id == asked }?.exchanges.map(\.question), ["Why?"])
        XCTAssertEqual(desk.question.text, "And then?")
    }

    // MARK: - An answer as it is written

    /// Sends a question whose answer has begun with one part shown; its task ends once `letGo` or a stop has ended it.
    private func begun(_ desk: AssistantDesk) async throws -> Task<Void, Never> {
        AssistantStub.answers = ["status": status()]
        AssistantStub.begun = AssistantEvents.stream(AssistantEvents.reply("answering", parts: 0), AssistantEvents.reply("answering", parts: 1))
        desk.question.text = "Why?"
        let ask = try await aboutThePiece()
        let sending = Task { await desk.send(about: ask) }
        for _ in 0..<500 where desk.askedHere?.reply?.parts.count != 1 { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(desk.askedHere?.reply?.parts.map(\.heading), ["Part 1"], "read before the rest is written")
        XCTAssertEqual(desk.phase, .answering)
        XCTAssertEqual(desk.question.text, "", "it stands in the conversation, and the field is free (B-24l)")
        return sending
    }

    /// The panel scrolls to the line that says where the question is, so no moment has the question without it.
    func testAQuestionIsNeverOnItsWayWithNoPhase() async throws {
        let desk = await make().desk
        AssistantStub.answers = ["status": status()]
        desk.question.text = "Why?"
        let ask = try await aboutThePiece()
        var phases: [AssistantPhase] = []
        let watching = desk.$asked.sink { if $0 != nil { phases.append(desk.phase) } }
        await desk.send(about: ask)
        watching.cancel()
        XCTAssertEqual(phases.first, .sending)
    }

    /// Whatever ends it, the parts shown stay with one line that says why, and the question can be asked again (the same
    /// rule for an answer cut at its length); of a declined one nothing stays.
    func testAnAnswerGrowsAndHoweverItBreaksOffItsPartsStay() async throws {
        let ends: [(rest: Data?, parts: Int?, note: String?)] = [
            (AssistantEvents.stream(AssistantEvents.reply("answering", parts: 2), AssistantEvents.reply("answer", parts: 3)), 3, nil),
            (AssistantEvents.stream(AssistantEvents.reply("unanswered", parts: 2, reason: "cutOff")), 2, "mentor.reason.cutOff"),
            (AssistantEvents.stream(AssistantEvents.reply("unanswered", parts: 1, reason: "timeout")), 1, "mentor.reason.timeout"),
            (nil, 1, "mentor.unreachable"),
            (Data(), 1, "padAssistant.serverError"),
            (AssistantEvents.stream(#"{"kind": "unanswered", "reason": "declined"}"#), nil, "mentor.reason.declined"),
        ]
        for (rest, parts, note) in ends {
            let fixture = await make()
            let desk = fixture.desk
            let sending = try await begun(desk)
            let id = desk.askedHere?.id
            AssistantStub.answers["turn"] = rest.map { (200, $0) }
            letGo()
            await sending.value
            XCTAssertNil(desk.asked)
            XCTAssertEqual(desk.phase, .idle)
            let kept = await fixture.store.read("p1").list.first
            guard let parts else {
                XCTAssertNil(kept, "nothing of it stands")
                XCTAssertEqual(desk.standing, note)
                XCTAssertEqual(desk.question.text, "Why?")
                continue
            }
            XCTAssertNil(desk.standing)
            XCTAssertEqual(desk.question.text, "", "it is in the conversation")
            XCTAssertEqual(kept?.exchanges.map(\.id), [try XCTUnwrap(id)], "the answer shown, not another")
            XCTAssertEqual(kept?.exchanges.first?.reply?.parts.count, parts)
            XCTAssertEqual(kept?.exchanges.first?.note, note)
            XCTAssertEqual(kept?.history.map(\.text), ["Why?", "A minor, \(parts)"], "the next question goes on from what stands")
        }
    }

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

        AssistantStub.answers = [:]
        await desk.send(about: ask)
        XCTAssertEqual(desk.standing, "mentor.offline")
        AssistantStub.answers = ["status": status()]
        await desk.opened(ask.relay)
        XCTAssertNil(desk.standing, "the network is back")
        XCTAssertEqual(desk.question.text, "Why?")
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

    /// E-assistant-13: the piece closed stops the model, and the parts shown stay.
    func testClosingThePieceStopsTheModel() async throws {
        let fixture = await make()
        let desk = fixture.desk
        let sending = try await begun(desk)
        desk.leave()
        XCTAssertNil(desk.asked)
        XCTAssertEqual(desk.phase, .idle)
        let kept = fixture.conversations.current?.exchanges.first
        XCTAssertEqual(kept?.reply?.parts.count, 1)
        XCTAssertEqual(kept?.note, RelayProblem.closed.note)
        XCTAssertEqual(desk.question.text, "")
        await sending.value
        for _ in 0..<500 where !AssistantStub.stopped { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(AssistantStub.stopped, "the connection is closed, which stops the provider's request")
        letGo()
        XCTAssertEqual(fixture.conversations.current?.exchanges.count, 1, "once")
    }

    /// E-assistant-13: a piece closed while an answer is on its way keeps the parts shown; with none, the question.
    func testAPieceClosedMeanwhileKeepsWhatWasShownOrTheQuestion() async throws {
        let shown = await make()
        let begun = try await begun(shown.desk)
        shown.desk.leave()
        let parts = await shown.store.read("p1").list
        XCTAssertEqual(parts.first?.exchanges.map { $0.reply?.parts.count }, [1], "kept at once, whatever becomes of the app")
        letGo()
        await begun.value

        let fixture = await make()
        let sending = try await held("Why?", fixture.desk, try await aboutThePiece())
        fixture.desk.leave()
        letGo()
        await sending.value
        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept.first?.exchanges.map(\.question), ["Why?"])
        XCTAssertEqual(kept.first?.exchanges.map(\.note), ["mentor.closed"], "no answer comes after")
        XCTAssertEqual(kept.first?.history, [])
    }

    /// A question whose answer broke off is written in the field again; its parts stay to be read.
    func testAnAnswerThatBrokeOffStaysWhenItsQuestionIsAskedAgain() async throws {
        let fixture = await make()
        let desk = fixture.desk
        let sending = try await begun(desk)
        desk.leave()
        letGo()
        await sending.value
        let broken = try XCTUnwrap(fixture.conversations.current?.exchanges.first)
        desk.askAgain(broken)
        XCTAssertEqual(desk.question.text, "Why?")
        XCTAssertEqual(fixture.conversations.current?.exchanges, [broken])
    }

    /// A question left with no answer goes back to the field to be asked again, never over another one written there.
    func testAQuestionWithNoAnswerIsAskedAgainFromTheField() async throws {
        let fixture = await make()
        let desk = fixture.desk
        var failed = AssistantExchange(id: "e1", question: "Why?", scope: "The whole piece")
        failed.note = RelayProblem.closed.note
        fixture.conversations.join(failed, to: fixture.conversations.asking(), answer: nil)
        desk.question.text = "Another"
        desk.askAgain(failed)
        XCTAssertEqual(desk.question.text, "Another")
        XCTAssertEqual(fixture.conversations.chats.count, 1)
        desk.question.text = ""
        desk.askAgain(failed)
        XCTAssertEqual(desk.question.text, "Why?")
        XCTAssertEqual(fixture.conversations.chats, [], "with no other question, its conversation goes")
        XCTAssertNil(fixture.conversations.currentId)
    }
}
