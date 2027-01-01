import XCTest
@testable import MotiffLab

/// What a message of «Написать нам» holds (behavior.md, part 13; MSG-01…MSG-09): the words, what is added, the address.
final class FeedbackDraftTests: XCTestCase {
    static let facts = FeedbackFacts(app: "Motiff Lab 1.39", system: "iPadOS 26.2", device: "iPad Pro 11″ (M4)", language: "русский")
    static let assistant = FeedbackOrigin(
        topic: .music, screen: "Ассистент", quote: "Здесь до мажор: в басу C, а в мелодии нет соль-диеза.", piece: "К Элизе, такты 1–8")

    private func draft(_ origin: FeedbackOrigin = FeedbackOrigin(screen: "Настройки")) -> FeedbackDraft {
        FeedbackDraft(from: origin, facts: Self.facts)
    }

    /// The bytes the server's own test reads (tests/contracts/feedback-message.json, FeedbackApiTests).
    func testTheMessageIsTheOneTheServerReads() throws {
        var draft = FeedbackDraft(from: Self.assistant, facts: Self.facts, id: UUID(uuidString: "6F1C1B1E-3A52-4C0E-9F0E-5B0F6F7C0A11")!)
        draft.better = " Это ля минор, соль-диез есть в такте 7.\n"
        draft.email = "anna@example.com "
        draft.addsPiece = true
        draft.addsPicture = true
        let contract = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/feedback-message.json")
        let body = try draft.message(picture: Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])).body()
        XCTAssertEqual(String(decoding: body, as: UTF8.self) + "\n", try String(contentsOf: contract, encoding: .utf8))
    }

    /// The piece, the picture and the address are off until the musician adds them, and nothing of them goes.
    func testNothingIsAddedUntilTheMusicianAddsIt() {
        var draft = draft(Self.assistant)
        let message = draft.message(picture: Data([0xFF]))
        XCTAssertNil(message.piece)
        XCTAssertNil(message.screenshot)
        XCTAssertNil(message.email)
        XCTAssertNil(message.better)
        XCTAssertEqual(draft.goes(.of("ru")), ["Motiff Lab 1.39, iPadOS 26.2", "iPad Pro 11″ (M4), русский", "Экран: Ассистент"])
        draft.addsPiece = true
        draft.email = "anna@example.com"
        XCTAssertEqual(draft.goes(.of("ru")).suffix(2), ["К Элизе, такты 1–8", "Почта: anna@example.com"])
    }

    /// The app's words stand only under «Неверно о музыке»; the musician's own stay through another topic.
    func testATopicChangesTheField() {
        var draft = draft(Self.assistant)
        XCTAssertEqual(draft.text, Self.assistant.quote)
        XCTAssertTrue(draft.mayGo, "how it should be may be left unknown")
        draft.better = "Ля минор"
        draft.topic = .broken
        XCTAssertNil(draft.quote)
        XCTAssertFalse(draft.mayGo)
        draft.words = "Пропала левая рука"
        XCTAssertNil(draft.message(picture: nil).better, "the field of another topic is not shown, so it does not go")
        draft.topic = .question
        XCTAssertEqual(draft.text, "Пропала левая рука")
        draft.topic = .music
        XCTAssertEqual(draft.message(picture: nil).better, "Ля минор")
    }

    func testADraftIsKeptOnlyForWhatTheMusicianDid() {
        var draft = draft(Self.assistant)
        XCTAssertTrue(draft.isUntouched)
        draft.topic = .broken
        draft.words = " \n"
        XCTAssertTrue(draft.isUntouched)
        draft.email = "a"
        XCTAssertFalse(draft.isUntouched)
    }

    /// The server counts UTF-16 units and refuses a longer text; no letter is cut in half.
    func testALongTextIsCutToWhatTheServerTakes() {
        var draft = draft()
        draft.words = String(repeating: "𝄞", count: 3000)
        let text = draft.message(picture: nil).text
        XCTAssertEqual(text.utf16.count, FeedbackMessage.longestText)
        XCTAssertEqual(Set(text), ["𝄞"])
    }

    func testAnAddress() {
        let cases: [(String, FeedbackAddress)] = [
            ("", .none), ("  ", .none), (" anna@example.com ", .fits), ("anna+stave@example.co.uk", .fits), ("anna@почта.рф", .fits),
            ("anna@", .wrong), ("anna", .wrong), ("anna@example", .wrong), ("anna@example.", .wrong), ("a b@example.com", .wrong),
            ("anna@b@example.com", .wrong), ("анна@example.com", .wrong), ("anna,irina@example.com", .wrong), ("anna..a@example.com", .wrong),
            ("anna@-example.com", .wrong), (String(repeating: "a", count: 250) + "@b.com", .wrong),
            ("anna@gmial.com", .mistyped(meant: "anna@gmail.com")), ("anna@gmail.con", .mistyped(meant: "anna@gmail.com")),
            ("anna@gmal.com", .mistyped(meant: "anna@gmail.com")), ("anna@Gmaill.com", .mistyped(meant: "anna@gmail.com")),
            ("anna@yandx.ru", .mistyped(meant: "anna@yandex.ru")), ("anna@Gmail.com", .fits), ("anna@ymail.com", .fits),
            ("anna@mail.com", .fits), ("anna@mail.ru", .fits),
        ]
        for (typed, expected) in cases { XCTAssertEqual(FeedbackAddress(typed: typed), expected, typed) }
    }

    func testAMistypedAddressMayGoAndAWrongOneMayNot() {
        var draft = draft()
        draft.words = "Спасибо"
        draft.email = "anna@gmial.com"
        XCTAssertTrue(draft.mayGo)
        draft.email = "anna@"
        XCTAssertFalse(draft.mayGo)
    }

    func testTheFactsAreWrittenAsTheMusicianKnowsThem() {
        XCTAssertEqual(FeedbackFacts.app(version: "v1.39", name: "Motiff Lab"), "Motiff Lab 1.39")
        XCTAssertEqual(FeedbackFacts.app(version: "develop 1a2b3c4", name: "Motiff Lab"), "Motiff Lab develop 1a2b3c4")
        XCTAssertEqual(FeedbackFacts.system(OperatingSystemVersion(majorVersion: 26, minorVersion: 2, patchVersion: 0)), "iPadOS 26.2")
        XCTAssertEqual(FeedbackFacts.system(OperatingSystemVersion(majorVersion: 26, minorVersion: 2, patchVersion: 1)), "iPadOS 26.2.1")
        XCTAssertEqual(DeviceName.name(of: "iPad16,3"), "iPad Pro 11″ (M4)")
        XCTAssertEqual(DeviceName.name(of: "iPad8,12", decimal: ","), "iPad Pro 12,9″ (A12Z)")
        XCTAssertEqual(DeviceName.name(of: "iPad99,1"), "iPad99,1")
        XCTAssertEqual(FeedbackFacts.now(language: "ru").language, "русский")
    }
}
