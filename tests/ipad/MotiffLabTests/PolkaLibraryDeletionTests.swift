import XCTest

@testable import MotiffLab

/// What the library says goes with the pieces it is asked to delete (B-141; Andrei, 2026-12-22, answer 6).
final class PolkaLibraryDeletionTests: XCTestCase {
    private let text = UIText(language: "ru")

    private func entry(_ file: String, _ project: String?) -> LibraryEntry {
        LibraryEntry(url: URL(fileURLWithPath: "/library/\(file)"), project: project, title: "К Элизе", composer: nil, tags: [], modified: Date(timeIntervalSince1970: 0))
    }

    func off_testTheConversationsAreNamedAndNoneIsNotShown() {
        let elise = entry("elise.motiff.json", "p1")
        let one = PolkaLibraryDeletion(pieces: [elise.url], entries: [elise])
        XCTAssertTrue(one.line(text, conversations: 3).hasSuffix("Вместе с пьесой уйдут разговоры с ассистентом: 3."))
        XCTAssertTrue(one.line(text, conversations: 3).hasPrefix(one.line(text, conversations: 0)))
        XCTAssertFalse(one.line(text, conversations: 0).contains("ассистент"), "a line with zero is not shown")
        let waltz = entry("waltz.motiff.json", "p2")
        let several = PolkaLibraryDeletion(pieces: [elise.url, waltz.url], entries: [elise, waltz])
        XCTAssertTrue(several.line(text, conversations: 5).hasSuffix("Вместе с пьесами уйдут разговоры с ассистентом: 5."))
    }

    func off_testOnlyAPieceNoOtherFileHoldsTakesItsConversations() {
        let first = entry("elise.motiff.json", "p1"), copy = entry("elise 2.motiff.json", "p1"), unread = entry("broken.motiff.json", nil)
        XCTAssertEqual(PolkaLibraryDeletion(pieces: [first.url], entries: [first, copy, unread]).projects, [], "the copy still has them")
        XCTAssertEqual(PolkaLibraryDeletion(pieces: [first.url, copy.url, unread.url], entries: [first, copy, unread]).projects, ["p1"])
    }
}
