import XCTest

@testable import MotiffLab

/// What stands between a question and its answer (brief 4.14.6), as the API's answers become the states the panel says,
/// each with what to do about it; and the turns a question makes.
@MainActor
final class AssistantStatesTests: XCTestCase {
    private static let aboutPlace = ["mentor.placeGone", "mentor.tooLarge", "mentor.placesTooLarge", "mentor.pieceTooLarge", "mentor.noNotes"]

    func testEachProblemSaysWhatToDo() {
        XCTAssertEqual(AssistantRecovery.of("mentor.signIn"), .signIn)
        XCTAssertEqual(AssistantRecovery.of("mentor.pro"), .pro)
        XCTAssertEqual(AssistantRecovery.of("mentor.noConsent"), .consent)
        for looked in ["mentor.offline", "mentor.unreachable", "mentor.notConfigured"] {
            XCTAssertEqual(AssistantRecovery.of(looked), .checkAgain, looked)
        }
        for retried in ["padAssistant.serverError", "mentor.reason.timeout", "mentor.reason.other"] {
            XCTAssertEqual(AssistantRecovery.of(retried), .retry, retried)
        }
        for said in ["mentor.notAllowed", "mentor.dailyCap", "mentor.tooLarge", "mentor.placeGone", "mentor.refused", "mentor.outdated", "mentor.reason.declined"] {
            XCTAssertEqual(AssistantRecovery.of(said), .nothing, said)
        }
        for gate in ["mentor.signIn", "mentor.pro", "mentor.noConsent"] { XCTAssertTrue(AssistantRecovery.isGate(gate), gate) }
        XCTAssertFalse(AssistantRecovery.isGate("mentor.offline"))
        XCTAssertFalse(AssistantRecovery.isGate(nil))
        for place in Self.aboutPlace { XCTAssertTrue(AssistantRecovery.isAboutPlace(place), place) }
        XCTAssertFalse(AssistantRecovery.isAboutPlace("mentor.dailyCap"))
    }

    func testEveryStateAndProblemIsSaidInBothLanguages() {
        let problems: [RelayProblem] = [.notSignedIn, .offline, .unreachable, .notAllowed, .pro, .consent, .tooLarge, .dailyCap, .refused, .server, .closed, .noKey]
        let reasons = ["declined", "cutOff", "empty", "toolLimit", "timeout", "modelError", "keyRefused", "modelNotAllowed", "noCredit", "rateLimit", nil].map { AssistantReply.note(unanswered: $0) }
        let notes = problems.map(\.note) + reasons + Self.aboutPlace + ["mentor.notConfigured", "mentor.outdated"]
        let lines = notes.flatMap { [AssistantStanding.line($0, question: true), AssistantStanding.line($0, question: false)] }.compactMap { $0 }
        let keys = notes + notes.map(AssistantBrokenOff.line) + lines + [AssistantPhase.sending, .answering, .lookingUp].compactMap(\.key)
        XCTAssertNil(AssistantPhase.idle.key)
        for language in ["en", "ru"] {
            let text = UIText(language: language)
            for key in keys { XCTAssertNotEqual(text[key], key, "\(key) in \(language)") }
        }
    }

    /// Under the words of a state: whether the question went, once; the model's own reasons say it themselves.
    func testAStateSaysWhetherTheQuestionWent() {
        XCTAssertEqual(AssistantStanding.line("mentor.dailyCap", question: true), "padAssistant.consent.waits")
        XCTAssertEqual(AssistantStanding.line("padAssistant.serverError", question: true), "padAssistant.kept")
        XCTAssertNil(AssistantStanding.line("mentor.reason.timeout", question: true))
        XCTAssertNil(AssistantStanding.line("mentor.dailyCap", question: false), "no question is written")
        XCTAssertNil(AssistantStanding.line("mentor.signIn", question: true), "the question is seen in the field")
    }

    func testAQuestionTooLargeSaysOfWhat() {
        var ask = AssistantAsk(piece: 0, scope: "", language: "ru", relay: AssistantFixture.signedOut)
        XCTAssertEqual(AssistantAsker.tooLarge(ask), "mentor.pieceTooLarge")
        ask.places = [0..<1920]
        XCTAssertEqual(AssistantAsker.tooLarge(ask), "mentor.tooLarge")
        ask.places.append(1920..<3840)
        XCTAssertEqual(AssistantAsker.tooLarge(ask), "mentor.placesTooLarge")
    }

    /// Music-core refuses more than 200 UTF-16 units, so names with emoji are cut by the same count.
    func testWhatAQuestionWasAboutIsCutAsMusicCoreCounts() {
        XCTAssertEqual(AssistantEntry.question("?", about: String(repeating: "🎹", count: 150)).about?.utf16.count, 200)
    }

    func testTheAPIsAnswersBecomeTheStatesThePanelShows() async {
        let relay = AssistantFixture.relay()
        AssistantStub.answers = ["status": (200, Data(#"{"configured": true, "allowed": true, "pro": false, "left": 5}"#.utf8))]
        let (status, problem) = await relay.status()
        XCTAssertEqual(AssistantStanding.note(status: status, problem: problem), "mentor.pro", "the Pro gate as the API says it")
        AssistantStub.answers = ["status": (200, Data(#"{"configured": true, "allowed": true, "pro": true, "left": 5}"#.utf8))]
        let ready = await relay.status()
        XCTAssertNil(AssistantStanding.note(status: ready.0, problem: ready.1))
        AssistantStub.answers = ["status": (401, Data())]
        let expired = await relay.status()
        XCTAssertEqual(AssistantStanding.note(status: expired.0, problem: expired.1), "mentor.signIn")
        AssistantStub.answers = [:]
        let offline = await relay.status()
        XCTAssertEqual(AssistantStanding.note(status: offline.0, problem: offline.1), "mentor.offline", "no connection")

        AssistantStub.answers = ["turn": (503, Data("Service Unavailable".utf8))]
        let failed = await relay.turn(Data("{}".utf8)) { _ in }
        XCTAssertNil(failed.0)
        XCTAssertEqual(failed.1, .server)
        AssistantStub.answers = ["turn": (200, Data(#"{"kind": "something else"}"#.utf8))]
        let unread = await relay.turn(Data("{}".utf8)) { _ in }
        XCTAssertEqual(unread.1, .server, "an answer the iPad cannot read is the server's error")
        AssistantStub.answers = ["turn": (200, Data(AssistantStub.answer.utf8))]
        let answered = await relay.turn(Data("{}".utf8)) { _ in }
        guard case let .answer(shown)? = answered.0 else { return XCTFail("answered") }
        XCTAssertEqual(shown.text, "A minor [[key]]")
        XCTAssertEqual(shown.answer.lead.map(\.text), ["A minor"])
        XCTAssertNil(answered.1)
    }

    func testTheNextQuestionSendsTheConversationBeforeIt() async {
        let context = JSONValue.parse(#"{"digest": {"ids": ["key"], "items": [{"id": "key", "kind": "key", "text": "A minor"}]}}"#)!
        let before = AssistantChat(id: "c1", started: Date(timeIntervalSince1970: 0), updated: Date(timeIntervalSince1970: 0))
            .asking("What key is it in?")
            .answered("A minor [[key]]")
        var sent: JSONValue?
        let turns = AssistantTurns(consent: AssistantAgreement(version: "2.0"), send: { body, _ in
            sent = JSONValue.parse(body)
            return (JSONValue.parse(AssistantStub.answer).flatMap { AssistantReply($0) }, nil)
        }, run: { _ in .null })
        let outcome = await turns.ask("Does it change?", in: before, context: context, language: "en")
        guard case let .answered(answered, _) = outcome else { return XCTFail("answered") }
        guard case let .array(history)? = sent?["history"] else { return XCTFail("a history") }
        XCTAssertEqual(history.count, 3, "the first question, its answer and the new question")
        XCTAssertEqual(sent?["context"], context, "the question's context goes with every turn")
        XCTAssertEqual(answered.history.map(\.kind), [.question, .answer, .question, .answer])
    }
}
