import XCTest

@testable import MotiffLab

/// The assistant of 1.2, option A, on the iPad (docs/ux-baseline.md, ASST-01 to ASST-03; the plan of 1.2, item 3 and
/// answer 6, approved 2026-11-20 11:26 UTC; ADR 0028 and 0045): why there is no answer, said in words; the consent asked
/// once more because its list grew; and since 1.5 a question not sent kept by the closed panel (ASST-04). Taken through the
/// assistant's own types and controller, over the real music-core; no
/// network: the answers are written here as the API sends them. The panel's look is the device's.
@MainActor
final class AssistantBaselineTests: XCTestCase {
    private var opened: [Int32] = []
    private var folders: [URL] = []
    private let russian = UIText(language: "ru")

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
        for folder in folders { try? FileManager.default.removeItem(at: folder) }
        folders = []
    }

    /// The assistant's controller as the app makes it, over settings of its own (`defaults`) and a store in a folder of its own.
    private func assistant(over defaults: UserDefaults) -> AssistantController {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("assistant-baseline-\(UUID().uuidString)")
        folders.append(folder)
        return AssistantController(store: AssistantStore(files: ConversationFiles(folder: folder)), defaults: defaults)
    }

    /// ASST-01: an answer is the model's, checked, never a template in its place; where there is none the app says so and why,
    /// in words, and keeps the question; a reason this iPad does not know is said in general words.
    func testASST01NoAnswerSaysWhyInWordsAndKeepsTheQuestion() throws {
        let sent = try XCTUnwrap(JSONValue.parse(#"{"kind": "unanswered", "reason": "timeout"}"#))
        XCTAssertEqual(AssistantReply(sent), .unanswered(reason: "timeout"), "the API's reason is read")
        XCTAssertEqual(russian[AssistantReply.note(unanswered: "timeout")], "Модель не ответила вовремя. Вопрос остался, спросите ещё раз.")
        let later = AssistantReply.note(unanswered: "aReasonOfLater")
        XCTAssertEqual(later, "mentor.reason.other", "an unknown reason, in general words")
        XCTAssertNotEqual(russian[later], later)
        XCTAssertEqual(AssistantRecovery.of(later), .retry, "the question is there to ask again")
    }

    /// ASST-03: one consent for the piece and its drafts lists what a question sends (2.0's list); a player who agreed to a
    /// list of 1.x is asked again, with what is new; agreed, they are not asked again until the list or the company changes.
    func testASST03AConsentToTheEarlierListIsAskedOnceMore() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "assistant-baseline-\(UUID().uuidString)"))
        defaults.set("v1.2", forKey: AssistantConsent.key)
        let earlier = assistant(over: defaults).consent
        let before = await earlier.covering()
        XCTAssertNil(before, "the consent to the earlier list does not cover the new one")
        XCTAssertEqual(earlier.list?.state, .again)
        XCTAssertEqual(earlier.list?.added.isEmpty, false, "so it is asked again, saying what is new")
        await earlier.agree()
        let later = assistant(over: defaults).consent
        let after = await later.covering()
        XCTAssertNotNil(after, "asked once, for the piece and its drafts alike")
        XCTAssertEqual(later.list?.added, [])
    }

    /// ASST-03: since 1.33 the notes of every place attached to the question go, with the whole piece all of them; a player who
    /// agreed to 2.0's list, where they did not, is asked again about that alone, and until then nothing goes.
    func testASST03TheNotesOfTheWholePieceGoOnlyUnderANewConsent() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "assistant-baseline-\(UUID().uuidString)"))
        defaults.set(try JSONEncoder().encode(AssistantAgreement(version: "2.0")), forKey: AssistantConsent.key)
        let earlier = assistant(over: defaults).consent
        let before = await earlier.covering()
        XCTAssertNil(before, "the consent to 2.0's list does not cover the notes of the whole piece")
        let added = try XCTUnwrap(earlier.list).added
        XCTAssertEqual(added.map { russian[$0.key] },
                       ["ноты всех мест, приложенных к вопросу или названных в нём; если приложена вся пьеса, все её ноты; пробы в черновике"])
        await earlier.agree()
        let after = await assistant(over: defaults).consent.covering()
        XCTAssertNotNil(after)
    }
}
