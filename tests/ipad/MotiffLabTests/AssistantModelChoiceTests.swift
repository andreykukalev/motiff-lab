import XCTest

@testable import MotiffLab

/// Whose model answers (ADR 0045 section 4, of 2026-12-26): the app's or Claude on the musician's own key, over a safe of
/// the test's own, the music-core of the tests and a pretend API (`AssistantStub`), no keychain and no network.
@MainActor
final class AssistantModelChoiceTests: AssistantTestCase {
    /// The keychain in the test's memory; `works` false: it takes nothing and lets nothing go.
    private final class Safe: KeySafe {
        var secret: String?
        var works = true

        func read() -> String? { secret }

        func write(_ secret: String?) -> Bool {
            if works { self.secret = secret }
            return works
        }
    }

    private let key = "sk-ant-api03-the_musicians-own"
    private let safe = Safe()
    private let defaults = UserDefaults(suiteName: "assistant-model-\(UUID().uuidString)")!

    private func choice() -> AssistantModelChoice { AssistantModelChoice(defaults: defaults, safe: safe) }

    private func status(_ fields: String) -> (Int, Data) {
        (200, Data(#"{\#(fields), "allowed": true, "pro": true, "left": 5}"#.utf8))
    }

    func testTheAppsModelAnswersUntilAnotherIsChosen() {
        XCTAssertEqual(choice().source, .motiff)
        XCTAssertEqual(choice().route, .app)
        safe.secret = key
        XCTAssertEqual(choice().route, .app, "a key kept goes nowhere while the app's model answers")
    }

    func testTheKeyIsInTheSafeAloneAndTheChoiceIsKept() {
        let model = choice()
        model.choose(.claude)
        XCTAssertEqual(model.route, .ownKey(nil))
        XCTAssertNil(model.keep(key: " \(key)\n"), "pasted with what stood round it")
        XCTAssertEqual(safe.secret, key)
        XCTAssertEqual(model.standing, .init(source: .claude, keyEnd: "-own"))
        XCTAssertFalse(defaults.dictionaryRepresentation().values.contains { "\($0)".contains(key) }, "not in the settings")

        let later = choice()
        XCTAssertEqual(later.standing, model.standing, "the app opened again")
        XCTAssertEqual(later.route, .ownKey(key))
        XCTAssertTrue(later.forgetKey())
        XCTAssertNil(safe.secret)
        XCTAssertEqual(later.standing, .init(source: .claude, keyEnd: nil))
    }

    /// A subscription's sign-in token would use up the subscription's own limits: only a Console key is taken.
    func testWhatIsNoClaudeKeyIsNotKept() {
        let model = choice()
        for typed in ["sk-ant-oat01-subscription", "sk-proj-another", "sk-ant-api03-one two", "", "hello"] {
            XCTAssertEqual(model.keep(key: typed), .notAKey, typed)
        }
        XCTAssertNil(safe.secret)
        XCTAssertNil(model.standing.keyEnd)
    }

    func testASafeThatDoesNotAnswerIsSaid() {
        let model = choice()
        safe.works = false
        XCTAssertEqual(model.keep(key: key), .notKept)
        XCTAssertNil(model.standing.keyEnd, "never shown as saved")
        safe.works = true
        XCTAssertNil(model.keep(key: key))
        safe.works = false
        XCTAssertFalse(model.forgetKey())
        XCTAssertEqual(model.standing.keyEnd, "-own", "still there, still shown")
    }

    /// The key goes with a question alone, and only where Claude was chosen.
    func testTheKeyGoesOnlyWithAQuestionToClaude() async {
        AssistantStub.answers = ["status": status(#""configured": true, "ownKey": true"#), "turn": (200, Data(AssistantStub.answer.utf8))]
        let relay = AssistantFixture.relay()
        for model in [AssistantRelay.Model.app, .ownKey(key)] {
            _ = await relay.answered(by: model).status()
            _ = await relay.answered(by: model).turn(Data("{}".utf8)) { _ in }
        }
        XCTAssertEqual(AssistantStub.asked, ["status", "turn", "status", "turn"])
        XCTAssertEqual(AssistantStub.keys, [nil, nil, nil, key])
    }

    func testWithNoKeyNothingGoesAndTheNoteLeadsToTheSettings() async {
        AssistantStub.answers = ["status": status(#""configured": true, "ownKey": true"#), "turn": (200, Data(AssistantStub.answer.utf8))]
        let relay = AssistantFixture.relay().answered(by: .ownKey(nil))
        let standing = await relay.status()
        XCTAssertEqual(AssistantStanding.note(status: standing.0, problem: standing.1), "mentor.noKey")
        let turn = await relay.turn(Data("{}".utf8)) { _ in }
        XCTAssertEqual(turn.1, .noKey)
        XCTAssertEqual(AssistantStub.asked, ["status"], "no question went")
        XCTAssertEqual(AssistantRecovery.of("mentor.noKey"), .key)
        for reason in ["keyRefused", "modelNotAllowed"] { XCTAssertEqual(AssistantRecovery.of("mentor.reason.\(reason)"), .key, reason) }
        for reason in ["noCredit", "rateLimit"] { XCTAssertEqual(AssistantRecovery.of("mentor.reason.\(reason)"), .retry, reason) }
    }

    /// Claude needs no model of the app's, but a server that knows of keys.
    func testTheServerSaysWhetherItTakesAKey() async {
        let relay = AssistantFixture.relay()
        AssistantStub.answers = ["status": status(#""configured": false, "ownKey": true"#)]
        let own = await relay.answered(by: .ownKey(key)).status()
        XCTAssertNil(own.0?.note)
        let app = await relay.status()
        XCTAssertEqual(app.0?.note, "mentor.notConfigured")
        AssistantStub.answers = ["status": status(#""configured": true"#)]
        let earlier = await relay.answered(by: .ownKey(key)).status()
        XCTAssertEqual(earlier.0?.note, "mentor.notConfigured", "a server from before keys")
    }

    /// Each company has a consent of its own; going back to a model agreed to asks nothing again.
    func testEachModelHasAConsentOfItsOwn() async throws {
        let model = choice()
        let consent = AssistantConsent(defaults: defaults, model: model)
        await consent.refresh()
        await consent.agree()
        XCTAssertTrue(consent.isGiven)

        model.choose(.claude)
        XCTAssertFalse(consent.isGiven, "at once, before the list is read")
        let covered = await consent.covering()
        XCTAssertNil(covered, "Anthropic was not agreed to")
        XCTAssertEqual(consent.list?.provider, "Anthropic")
        XCTAssertEqual(consent.list?.state, .first)
        XCTAssertEqual(consent.status, .never)
        await consent.agree()
        let toClaude = await consent.covering()
        XCTAssertEqual(toClaude?.provider, "Anthropic")
        consent.withdraw()

        model.choose(.motiff)
        let toTheApps = await consent.covering()
        XCTAssertNotNil(toTheApps, "agreed to before, and Claude's withdrawal is not its")
        XCTAssertNil(toTheApps?.provider)
        let later = AssistantConsent(defaults: defaults, model: model)
        model.choose(.claude)
        await later.refresh()
        XCTAssertFalse(later.isGiven, "withdrawn, kept over the app closed")

        AssistantConsent.keys.forEach(defaults.removeObject(forKey:))
        for source in AssistantModelSource.allCases {
            model.choose(source)
            XCTAssertNil(AssistantConsent(defaults: defaults, model: model).agreement, "the walk's fresh library: nothing left of \(source)")
        }
    }

    /// A desk with a question in its field, both models agreed to and the app's chosen, and the question's way to Claude.
    private func askingClaude() async throws -> (AssistantDesk, AssistantConsent, AssistantAsk) {
        let fixture = await make()
        let consent = fixture.assistant.consent
        consent.model.choose(.claude)
        await consent.refresh()
        await consent.agree()
        consent.model.choose(.motiff)
        await consent.refresh()
        XCTAssertTrue(consent.isGiven)
        var ask = try await aboutThePiece()
        ask.relay = ask.relay.answered(by: .ownKey(key))
        fixture.desk.question.text = "Why?"
        AssistantStub.answers = ["status": status(#""configured": true, "ownKey": true"#), "turn": (200, Data(AssistantStub.answer.utf8))]
        return (fixture.desk, consent, ask)
    }

    /// E-assistant-25: another model chosen while a question is on its way changes nothing for it.
    func testAQuestionGoesUnderTheConsentOfTheModelItIsAskedOf() async throws {
        let (desk, _, ask) = try await askingClaude()
        await desk.send(about: ask)
        XCTAssertNil(desk.standing)
        XCTAssertEqual(desk.question.text, "", "answered")
        XCTAssertEqual(AssistantStub.keys, [nil, key])
        XCTAssertEqual(AssistantStub.sent.map { $0["consent"]?["provider"]?.string }, ["Anthropic"])
    }

    /// E-assistant-25: the other model's consent does not cover what is left of the question.
    func testAConsentWithdrawnStopsItsQuestionThoughAnotherModelIsAgreedTo() async throws {
        let (desk, consent, ask) = try await askingClaude()
        consent.model.choose(.claude)
        await consent.refresh()
        AssistantStub.begun = Data()
        let sending = Task { await desk.send(about: ask) }
        for _ in 0..<500 where !AssistantStub.asked.contains("turn") { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(AssistantStub.keys, [nil, key], "the first turn is on its way to Claude")

        consent.withdraw()
        consent.model.choose(.motiff)
        await consent.refresh()
        XCTAssertTrue(consent.isGiven, "the app's model is agreed to")
        AssistantStub.begun = nil
        // Claude asks for a tool, so another turn would go; what was asked before is forgotten here.
        let call = #"{"kind": "toolCalls", "entry": {"kind": "toolCalls", "calls": [{"id": "1", "name": "notes.read", "arguments": {}}]}}"#
        AssistantStub.answers["turn"] = (200, Data(call.utf8))
        AssistantStub.release.signal()
        await sending.value
        XCTAssertEqual(AssistantStub.asked, [], "no further turn went")
        XCTAssertEqual(desk.question.text, "Why?", "to be sent to the model chosen now")
        XCTAssertNil(desk.standing, "nothing is left to agree to")
        let again = await consent.covering(.claude)
        XCTAssertNil(again)
    }

    func testEveryWordIsSaidInBothLanguages() {
        let keys = ["model", "key", "key.line", "key.save", "key.kept", "key.end", "key.delete", "key.notAKey", "key.notKept", "key.notDeleted", "key.settings"]
            + AssistantModelSource.allCases.flatMap { ["model.\($0.rawValue)", "model.\($0.rawValue).line"] }
        for language in ["en", "ru"] {
            let text = UIText(language: language)
            for key in keys.map({ "padAssistant.\($0)" }) { XCTAssertNotEqual(text[key], key, "\(key) in \(language)") }
        }
    }
}
