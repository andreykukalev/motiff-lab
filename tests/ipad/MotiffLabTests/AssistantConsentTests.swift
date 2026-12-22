import XCTest

@testable import MotiffLab

/// The assistant's one consent on the iPad (ADR 0045 section 4; brief 4.14.6; canvas B-24d, B-98, B-160), over
/// music-core's list: what is new, what is kept, a consent withdrawn, and its words in both languages.
@MainActor
final class AssistantConsentTests: XCTestCase {
    private func settings() throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: "assistant-consent-\(UUID().uuidString)"))
    }

    func testAFirstConsentIsOneListAndIsKeptWithItsDay() async throws {
        let defaults = try settings()
        let consent = AssistantConsent(defaults: defaults)
        let before = await consent.covering()
        XCTAssertNil(before, "nothing goes before it")
        let first = try XCTUnwrap(consent.list)
        XCTAssertEqual(first.state, .first)
        XCTAssertEqual(first.items.count, 8)
        XCTAssertEqual(first.added, [], "nothing is «новое» in a first consent")
        XCTAssertEqual(first.title, "padAssistant.consent.title")

        let day = Date(timeIntervalSince1970: 1_000)
        await consent.agree(at: day)
        XCTAssertTrue(consent.isGiven)
        let later = AssistantConsent(defaults: defaults)
        let covered = await later.covering()
        XCTAssertEqual(covered, AssistantAgreement(version: first.version, provider: first.provider, agreed: day))
    }

    func testAConsentOf1xIsAskedAgainWithWhatIsNew() async throws {
        let defaults = try settings()
        defaults.set("v1.2", forKey: AssistantConsent.key)
        let consent = AssistantConsent(defaults: defaults)
        await consent.refresh()
        XCTAssertFalse(consent.isGiven)
        let list = try XCTUnwrap(consent.list)
        XCTAssertEqual(list.state, .again)
        XCTAssertEqual(list.added.map(\.id), ["title", "questionNotes", "named", "work", "observations"])
        XCTAssertEqual(list.title, "padAssistant.consent.titleMore")
        XCTAssertEqual(list.asBefore(UIText(language: "ru")), "Ноты выбранного места, факты о месте и обо всей пьесе, ваш вопрос и разговор.")
        let unanswered = AssistantConsent(defaults: defaults)
        await unanswered.refresh()
        XCTAssertEqual(unanswered.list?.state, .again, "«Не сейчас» leaves it to be asked with the next question")
    }

    func testAWithdrawnConsentSendsNothingUntilItIsGivenAgain() async throws {
        let defaults = try settings()
        let consent = AssistantConsent(defaults: defaults)
        await consent.refresh()
        await consent.agree()
        let day = Date(timeIntervalSince1970: 2_000)
        consent.withdraw(at: day)
        let covered = await consent.covering()
        XCTAssertNil(covered)
        let later = AssistantConsent(defaults: defaults)
        await later.refresh()
        XCTAssertFalse(later.isGiven)
        XCTAssertEqual(later.agreement?.withdrawn, day)
        XCTAssertEqual(later.list?.added, [], "the same list has nothing new")
        await later.agree()
        XCTAssertTrue(later.isGiven)
        XCTAssertNil(later.agreement?.withdrawn)
    }

    /// Andrei, 2026-12-22: before the release the consent names the company whose model answers, and another company asks again.
    func testAnotherCompanyIsAskedAboutWithOneListAndIsNamed() throws {
        let sent = Data(#"{"version": "2.0", "provider": "Example", "state": "again", "items": [{"id": "title", "new": false}]}"#.utf8)
        let list = try JSONDecoder().decode(AssistantConsentList.self, from: sent)
        XCTAssertEqual(list.title, "padAssistant.consent.title")
        XCTAssertTrue(list.goes(UIText(language: "ru")).contains("Example"))
    }

    func testTheListIsSaidInBothLanguages() async throws {
        let consent = AssistantConsent(defaults: try settings())
        await consent.refresh()
        let list = try XCTUnwrap(consent.list)
        let around = ["title", "titleMore", "new", "asBefore", "never", "never.line", "never.files", "never.sound", "never.ink", "elsewhere", "agree", "notNow", "waits",
                      "given", "given.line", "withdraw", "receives", "withdrawn", "withdrawn.line", "give", "wouldReceive"].map { AssistantConsentList.words + $0 }
        for language in ["en", "ru"] {
            let text = UIText(language: language)
            for key in list.items.map(\.key) + around { XCTAssertNotEqual(text[key], key, "\(key) in \(language)") }
            XCTAssertFalse(list.goes(text).hasPrefix("padAssistant"))
        }
        XCTAssertEqual(list.goes(UIText(language: "ru")), "Идёт на сервер приложения, а с него модели ИИ.", "no company until it is chosen")
    }
}
