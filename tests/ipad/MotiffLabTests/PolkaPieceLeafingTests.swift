import XCTest

@testable import MotiffLab

/// «Стр. | Фразы» (PolkaPieceLeafing; kit rules, «Стр. | Фразы»; canvas IN-19…IN-21; issue #1414): what the shelf's arrows step by, the
/// page each brings, and where the notes' pages lie on the piece's line.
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
        XCTAssertEqual(session.phrases.leafing.landing(on: 3), 3...3)
        session.turn(toPage: 2)
        await until { page.shown == [2] }
        XCTAssertEqual(page.shown, [2])

        page.starts = [0, 4_800]
        session.score.handle(.pages(first: 1, last: 1, count: 4))
        await until { session.phrases.leafing.starts.isEmpty }
        XCTAssertEqual(session.phrases.leafing.starts, [], "laid out anew, the third page not told yet: none of the former ones")
    }

    /// Canvas IN-20 to the point: five pages, each as long as its music, 5 between two; the short last one keeps its number.
    func testTheLineHasEachPageAsLongAsItsMusic() {
        let starts: [CGFloat] = [142, 301.5, 433.9, 585.1, 761.6, 812]
        let map = PolkaPagesLineMap(starts: starts, shown: 1...1)
        XCTAssertFalse(map.ruled)
        XCTAssertEqual(map.line(1).upperBound, 296.5, accuracy: 0.1)
        XCTAssertEqual(map.line(4).lowerBound, 585.1, accuracy: 0.1)
        XCTAssertEqual(map.line(5).upperBound, 807, accuracy: 0.1)
        XCTAssertEqual(map.marks.map(\.words), ["1", "2", "3", "4", "5"])
        XCTAssertEqual(map.marks.map(\.inView), [true, false, false, false, false])
        XCTAssertEqual([0, 200, 298, 300, 700, 900].map { map.page(at: $0) }, [1, 1, 1, 2, 4, 5])
    }

    /// Canvas IN-20b to the point: open, each page's cell goes from where its music starts to where the next page's does, and a finger opens the
    /// page of the cell under it, past the ends too.
    func testTheOpenLineIsDividedIntoThePages() {
        let map = PolkaPagesLineMap(starts: [24, 209.4, 365.1, 543.1, 750.7, 810], shown: 1...1, open: true)
        XCTAssertEqual(map.line(1).upperBound, 209.4, accuracy: 0.1)
        XCTAssertEqual(map.line(5).upperBound, 810, accuracy: 0.1)
        XCTAssertEqual(map.marks.map(\.words), ["1", "2", "3", "4", "5"])
        XCTAssertEqual(map.marks.map { $0.x.rounded() }, [117, 287, 454, 647, 780])
        XCTAssertEqual([0, 209, 210, 600, 760, 830].map { map.page(at: $0) }, [1, 1, 2, 4, 5, 5])
    }

    /// The pages in view first on the open line, in full words, one or two.
    func testTheOpenLineSaysThePagesInView() {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_804, title: "None", pages: [], timemap: ""))
        session.score.handle(.pages(first: 1, last: 1, count: 5))
        XCTAssertEqual(session.openedPages, session.text.format("polkaPiece.strip.page", "1", "5"))
        session.score.handle(.pages(first: 3, last: 4, count: 5))
        XCTAssertEqual(session.openedPages, session.text.format("polkaPiece.strip.pages", "3", "4", "5"))
    }

    /// Pages too short for a number between their neighbours' go without it, never those in view.
    func testNoNumberStandsOnAnother() {
        let map = PolkaPagesLineMap(starts: [0, 100, 106, 112, 300], shown: 2...2)
        XCTAssertEqual(map.marks.map(\.words), ["1", "2", "4"])
    }
}
