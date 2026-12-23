import XCTest

@testable import MotiffLab

/// The assistant's panel in the open piece (brief 4.14.6): what stands in the way comes in its order, the question stays in
/// the field in every one of them and is never sent by itself, and an answer finds its conversation wherever the
/// musician is by then. Over the music-core of the tests and a pretend API (`AssistantStub`), no network.
@MainActor
final class AssistantDeskTests: XCTestCase {
    private var made: [AssistantFixture] = []
    private var opened: [Int32] = []

    override func setUp() async throws {
        AssistantStub.answers = [:]
        AssistantStub.turns = []
    }

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        for fixture in made { fixture.remove() }
        opened = []
        made = []
        AssistantStub.answers = [:]
        AssistantStub.turns = []
    }

    private func make(consent: Bool = true) async -> AssistantFixture {
        let fixture = await AssistantFixture.opened(consent: consent)
        made.append(fixture)
        return fixture
    }

    /// A question about the whole of the kit's piece, open in music-core.
    private func aboutThePiece() async throws -> AssistantAsk {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        opened.append(piece.id)
        return AssistantAsk(piece: piece.id, selection: nil, wholePiece: true, scope: "The whole piece", language: "en", relay: AssistantFixture.relay())
    }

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
        XCTAssertEqual(desk.question.text, "Why? ", "kept through all three")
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
        AssistantStub.holdTurn = true
        desk.question.text = question
        let sending = Task { await desk.send(about: ask) }
        for _ in 0..<500 where !AssistantStub.inTurn { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(AssistantStub.inTurn, "the question is on its way")
        return sending
    }

    private func letGo() {
        AssistantStub.holdTurn = false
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

    /// E-assistant-13: a piece closed while an answer is on its way keeps the question, and the answer takes its place.
    func testAPieceClosedMeanwhileKeepsTheQuestionAndThenItsAnswer() async throws {
        let fixture = await make()
        let desk = fixture.desk
        let sending = try await held("Why?", desk, try await aboutThePiece())
        desk.leave()
        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept.first?.exchanges.map(\.note), ["mentor.closed"], "kept at once, whatever becomes of the app")
        letGo()
        await sending.value
        let answered = await fixture.store.read("p1").list
        XCTAssertEqual(answered.first?.exchanges.map(\.question), ["Why?"], "once")
        XCTAssertNotNil(answered.first?.exchanges.first?.reply)
        XCTAssertNil(answered.first?.exchanges.first?.note)
        XCTAssertEqual(answered.first?.history.map(\.kind), [.question, .answer], "the next question has it")
    }

    /// E-assistant-13: the piece opened again before the answer came does not hear of it. «Спросить ещё раз» then shows the
    /// answer kept and takes nothing back.
    func testAnAnswerThatCameMeanwhileIsShownNotAskedAgain() async throws {
        let fixture = await make()
        let sending = try await held("Why?", fixture.desk, try await aboutThePiece())
        fixture.desk.leave()
        let reopened = AssistantController(store: fixture.store, consent: fixture.assistant.consent)
        await reopened.conversations.load(piece: "p1")
        let unanswered = try XCTUnwrap(reopened.conversations.current?.exchanges.first)
        XCTAssertEqual(unanswered.note, "mentor.closed")
        letGo()
        await sending.value
        XCTAssertNotNil(reopened.conversations.current?.exchanges.first?.note, "read before the answer came")
        await reopened.desk.takeBack(unanswered)
        XCTAssertEqual(reopened.desk.question.text, "")
        XCTAssertNotNil(reopened.conversations.current?.exchanges.first?.reply)
        let kept = await fixture.store.read("p1").list
        XCTAssertNotNil(kept.first?.exchanges.first?.reply)
    }

    /// A question left with no answer goes back to the field to be asked again, never over another one written there.
    func testAQuestionWithNoAnswerIsAskedAgainFromTheField() async throws {
        let fixture = await make()
        let desk = fixture.desk
        var failed = AssistantExchange(id: "e1", question: "Why?", scope: "The whole piece")
        failed.note = RelayProblem.closed.note
        fixture.conversations.join(failed, to: fixture.conversations.asking(), answer: nil)
        desk.question.text = "Another"
        await desk.takeBack(failed)
        XCTAssertEqual(desk.question.text, "Another")
        XCTAssertEqual(fixture.conversations.chats.count, 1)
        desk.question.text = ""
        await desk.takeBack(failed)
        XCTAssertEqual(desk.question.text, "Why?")
        XCTAssertEqual(fixture.conversations.chats, [], "with no other question, its conversation goes")
        XCTAssertNil(fixture.conversations.currentId)
    }
}
