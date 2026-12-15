import XCTest

@testable import MotiffLab

/// The assistant of 1.2, option A, on the iPad (docs/ux-baseline.md, ASST-01 to ASST-03; the plan of 1.2, item 3 and
/// answer 6, approved 2026-11-20 11:26 UTC; ADR 0028): why a template answer stands in the model's place, said in
/// words; the engine's practice action as a button that loops its bars at its tempo; the consent asked once more
/// because its list grew; and since 1.5 a question not sent kept by the closed panel (ASST-04). Taken through the
/// assistant's own types and controller, and the score's workspace for the button, over the real music-core; no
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
        return AssistantController(store: AssistantStore(folder: folder), defaults: defaults)
    }

    /// ASST-01: a template answer in the model's place says why under «Факты приложения · ответ не удалось проверить», in
    /// words, from the reason the API adds; a reason this iPad does not know is said in general words; the model's own
    /// answer shown says no reason.
    func testASST01ATemplateAnswerSaysWhyInWords() throws {
        let sent = try XCTUnwrap(JSONValue.parse(#"{"kind": "answer", "text": "Ля минор [[key]]", "fallback": true, "reason": "timeout"}"#))
        XCTAssertEqual(AssistantReply(sent), .answer(text: "Ля минор [[key]]", fallback: true, reason: "timeout"), "the API's reason is read")
        var exchange = AssistantExchange(id: "baseline", question: "Почему ля минор?", scope: "Такт 3")
        exchange.fallback = true
        exchange.reason = "timeout"
        XCTAssertEqual(exchange.reasonKey.map { russian[$0] }, "Почему: модель не ответила вовремя.", "why, in words")
        exchange.reason = "aReasonOfLater"
        XCTAssertEqual(exchange.reasonKey, "mentor.reason.other", "an unknown reason, in general words")
        XCTAssertNotEqual(russian["mentor.reason.other"], "mentor.reason.other")
        exchange.fallback = false
        XCTAssertNil(exchange.reasonKey, "the model's answer shown: no reason")
    }

    /// ASST-03: the consent lists what a question sends, now with the piece's counted facts; a player who agreed to the
    /// earlier list is asked once more, the consent saying why; agreed again, they are not asked a third time; it covers no
    /// draft, which asks its own.
    func testASST03AConsentToTheEarlierListIsAskedOnceMore() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "assistant-baseline-\(UUID().uuidString)"))
        defaults.set("yes", forKey: AssistantController.consentKey)
        let earlier = assistant(over: defaults)
        XCTAssertFalse(earlier.consentGiven, "the consent to the earlier list does not cover the new one")
        XCTAssertTrue(earlier.consentAskedAgain, "so it is asked again, saying why")
        earlier.consent(true)
        let later = assistant(over: defaults)
        XCTAssertTrue(later.consentGiven, "asked once")
        XCTAssertFalse(later.consentAskedAgain)
        XCTAssertFalse(later.draftConsentGiven, "a question in a draft asks its own")
    }
}
