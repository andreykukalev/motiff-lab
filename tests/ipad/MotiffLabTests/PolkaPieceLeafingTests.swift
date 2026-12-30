import XCTest

@testable import MotiffLab

/// «Стр. | Фразы» (PolkaPieceLeafing; kit rules, «Стр. | Фразы»; canvas IN-19…IN-21; issue #1414): what the shelf's arrows step by, the
/// page each brings, and where the notes' pages start.
@MainActor
final class PolkaPieceLeafingTests: XCTestCase {
    /// A page that knows where its pages begin, and is told to show one.
    private final class Pages: ScorePage {
        var starts: [Double] = []
        private(set) var shown: [Int] = []

        func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
            guard let page = (argument as? [String: Any])?["page"] as? Int else { return nil }
            if command == .showPage { shown.append(page) }
            return command == .firstTickOn && starts.indices.contains(page - 1) ? NSNumber(value: starts[page - 1]) : nil
        }

        func post(_ command: PageCommand, _ argument: Any) {}
    }

    private func defaults() throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: "leafing-\(UUID().uuidString)"))
    }

    /// With no own phrases the pages turn and there is nothing to choose; the first phrase brings the choice, «Стр.» chosen.
    func testThePagesAreChosenUntilTheMusicianChoosesThePhrases() async throws {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_801, title: "None", pages: [], timemap: ""))
        session.wire()
        XCTAssertFalse(session.phrases.leafing.choosable)
        XCTAssertEqual(session.phrases.leafing.by, .pages)

        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let leafing = kit.session.phrases.leafing
        XCTAssertTrue(leafing.choosable)
        XCTAssertEqual(leafing.by, .pages, "«Поставили первую фразу: включено «Стр.»»")
        let place = kit.session.score.selectionModel.selection, tick = kit.session.player.tick
        leafing.choose(.phrases)
        XCTAssertEqual(leafing.by, .phrases)
        XCTAssertEqual(kit.session.score.selectionModel.selection, place, "the place stays")
        XCTAssertEqual(kit.session.player.tick, tick, "and the cursor")
    }

    /// Kept for the piece on this iPad, and for no other piece.
    func testTheChoiceIsKeptForThePiece() throws {
        let defaults = try defaults()
        func leafing(_ id: String) throws -> PolkaPieceLeafing {
            var piece = OpenPiece(id: 9_000_802, title: "None", pages: [], timemap: "")
            piece.own = try XCTUnwrap(PieceSummary(answer: #"{"project": {"id": "\#(id)"}}"#))
            return PolkaPieceLeafing(piece: piece, score: ScoreController(mode: .select), defaults: defaults)
        }
        try leafing("one").choose(.phrases)
        XCTAssertEqual(try leafing("one").chosen, .phrases)
        XCTAssertEqual(try leafing("two").chosen, .pages)
        try leafing("one").choose(.pages)
        XCTAssertEqual(try leafing("one").chosen, .pages)
    }

    /// The window's sheet is one strip: there they go by phrases, whatever is chosen (E-leaf-10).
    func testTheArrowsGoByPhrasesInTheWindowOfTheFallingNotes() {
        XCTAssertTrue(PolkaPieceShelfMiddle.turnsPages(by: .pages, inWindow: false))
        XCTAssertFalse(PolkaPieceShelfMiddle.turnsPages(by: .pages, inWindow: true))
        XCTAssertFalse(PolkaPieceShelfMiddle.turnsPages(by: .phrases, inWindow: false))
    }

    /// The arrows lead to the page beside those in view, and nowhere at an end or before the pages are drawn.
    func testAnArrowBringsThePageBeside() {
        typealias Next = PolkaPieceLeafing.Next
        func next(_ first: Int, _ last: Int, _ count: Int) -> Next {
            PolkaPieceLeafing.next(from: ScoreController.PagesInView(first: first, last: last, count: count))
        }
        XCTAssertEqual(next(1, 1, 5), Next(back: nil, forward: 2))
        XCTAssertEqual(next(2, 3, 5), Next(back: 1, forward: 4), "two side by side")
        XCTAssertEqual(next(5, 5, 5), Next(back: 4, forward: nil))
        XCTAssertEqual(next(0, 0, 0), Next())
    }

    /// The page tells where its pages start once they are drawn, and an arrow has it show the one it leads to.
    func testThePagesAreReadAndBrought() async throws {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_803, title: "None", pages: [], timemap: ""))
        let page = Pages()
        page.starts = [0, 5_760, 11_520]
        session.score.scorePage = page
        session.wire()
        session.score.handle(.pages(first: 1, last: 1, count: 3))
        session.score.shown = true
        await until { session.phrases.leafing.starts == page.starts }
        XCTAssertEqual(session.phrases.leafing.starts, page.starts)
        session.turn(toPage: 2)
        await until { page.shown == [2] }
        XCTAssertEqual(page.shown, [2])

        page.starts = [0, 4_800]
        session.score.handle(.pages(first: 1, last: 1, count: 4))
        await until { session.phrases.leafing.starts.isEmpty }
        XCTAssertEqual(session.phrases.leafing.starts, [], "laid out anew, the third page not told yet: none of the former ones")
    }
}
