import XCTest

@testable import MotiffLab

/// Sight-reading through the stack (`PolkaSightInTurn`; instruction of 30 December, part 11, «Игра с листа подряд»), over the real library
/// and music-core: a turn past the end of a piece opens the next of the stack at its first page, back past its beginning the one before
/// at its last, with the mode going on, and everything it cannot read is passed over. A tap, a swipe, a key and a pedal come here alike
/// (`ConcertModeTests.testATurnPastTheEndsIsTold`, `PdfPastEndsTests`).
@MainActor
final class PolkaSightInTurnTests: OwnLibraryTestCase {
    private var views: PageViewModel!
    private var pieces: LibraryModel!
    private var stack: [LibraryEntry] = []
    private var unread: Set<URL> = []
    private var sight: PolkaSightInTurn!

    override func setUp() async throws {
        try await super.setUp()
        let folder = folder!
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "sight-\(UUID().uuidString)"))
        views = PageViewModel(defaults: defaults)
        pieces = LibraryModel(language: "en", folder: { folder }, defaults: defaults, pieceLeft: { [views] in views?.pieceClosed() })
        pieces.held.stays = { _ in true }
        sight = PolkaSightInTurn(library: pieces, rows: { [weak self] in self?.stack ?? [] }, reads: { [weak self] in self?.unread.contains($0) == false },
                                 pageViews: views)
    }

    override func tearDown() async throws {
        await pieces.held.close(pieces.held.left + [pieces.piece].compactMap { $0 })
        (sight, pieces) = (nil, nil)
        try await super.tearDown()
    }

    /// The stack of these pieces, the ones named in `lost` without a file.
    private func lies(_ titles: String, lost: String = "") throws {
        stack = try titles.map { title in
            let name = String(title)
            let url = lost.contains(title) ? folder.appendingPathComponent("\(name).motiff.json") : try KitPiece.file(name, id: "p_" + name, in: folder)
            return LibraryEntry(url: url, project: "p_" + name, title: name, composer: nil, tags: [], modified: Date(timeIntervalSinceReferenceDate: 0))
        }
    }

    private var open: String? { stack.first { $0.url == pieces.piece?.file }?.title }

    /// The piece on its way is on the screen, and its screen has it where it is read from: which end that was.
    private func comes() async throws -> PolkaSightInTurn.End? {
        for _ in 0..<200 {
            if let piece = pieces.piece, !pieces.opening, let end = sight.end(of: piece), views.concert, !views.nextAtSight {
                sight.stands(piece)
                return end
            }
            if sight.arriving == nil { return nil }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTFail("the piece did not come")
        return nil
    }

    /// #1511: five pieces in a row, forward and back, the mode never off.
    func testFivePiecesInARowForwardAndBack() async throws {
        try lies("ABCDE")
        sight.begin { _ in XCTFail("it opens") }
        var end = try await comes()
        XCTAssertEqual([open, sight.next?.title], ["A", "B"])
        XCTAssertEqual(end, .first)
        for title in ["B", "C", "D", "E"] {
            sight.go(1)
            sight.go(1)
            end = try await comes()
            XCTAssertEqual(open, title, "a second touch on the way asks for nothing")
            XCTAssertEqual(end, .first)
            XCTAssertTrue(views.concert)
        }
        XCTAssertNil(sight.next)
        sight.go(1)
        XCTAssertNil(sight.arriving, "after the last nothing happens")
        for title in ["D", "C", "B", "A"] {
            sight.go(-1)
            end = try await comes()
            XCTAssertEqual(open, title)
            XCTAssertEqual(end, .last)
        }
        sight.go(-1)
        XCTAssertNil(sight.arriving, "nor before the first")
    }

    func testItBeginsWithTheOpenPieceAsItStandsOrWithTheFirst() async throws {
        try lies("ABC")
        await pieces.openProject(stack[1].url)
        let id = try XCTUnwrap(pieces.piece?.id)
        var again = 0
        pieces.held.again = { again += 1 }
        sight.begin { _ in }
        XCTAssertEqual(again, 1, "from the library, it comes back from under it")
        let end = try await comes()
        XCTAssertEqual([open, sight.next?.title], ["B", "C"])
        XCTAssertEqual(end, .first)
        XCTAssertEqual(pieces.piece?.id, id, "the same open piece")
    }

    /// `piece` as its screen has it, `during` while its pages come to rest.
    private final class Pages: PolkaPagesAtSight {
        let piece: OpenPiece
        var during: () -> Void = {}
        private(set) var steps: [String] = []
        init(_ piece: OpenPiece) { self.piece = piece }
        func tellsPast(_ past: @escaping (_ by: Int) -> Void) {}
        func comeToRest() async {
            during()
            steps.append("rest")
        }
        func startSightReading() { steps.append("prepared") }
        func showEnd(last: Bool) async { steps.append(last ? "last" : "first") }
        var said: String { "" }
    }

    /// E-inturn-3: the pages are brought to their end only once nothing else moves them, and then the piece stands.
    func testAPieceThatComesIsPreparedAtRestAndBroughtToItsEnd() async throws {
        try lies("AB")
        await pieces.openProject(stack[0].url)
        let pages = Pages(try XCTUnwrap(pieces.piece))
        var came = await pages.comes(sight)
        XCTAssertFalse(came, "opened any other way, it stands as it was left")
        XCTAssertEqual(pages.steps, [])
        sight.begin { _ in }
        pages.during = { [sight] in XCTAssertNotNil(sight?.arriving, "under the clean paper until then") }
        came = await pages.comes(sight)
        XCTAssertTrue(came)
        XCTAssertEqual(pages.steps, ["rest", "prepared", "first"])
        XCTAssertNil(sight.arriving)
        sight.go(1)
        _ = try await comes()
        sight.go(-1)
        for _ in 0..<200 where pieces.opening || pieces.piece?.file != stack[0].url || views.nextAtSight { try await Task.sleep(for: .milliseconds(50)) }
        let back = Pages(try XCTUnwrap(pieces.piece))
        came = await back.comes(sight)
        XCTAssertTrue(came)
        XCTAssertEqual(back.steps, ["rest", "prepared", "last"])
    }

    /// E-inturn-6: the mode left while the piece comes is not brought back by it.
    func testTheModeLeftAsAPieceComesStaysOff() async throws {
        try lies("AB")
        await pieces.openProject(stack[0].url)
        sight.begin { _ in }
        let pages = Pages(try XCTUnwrap(pieces.piece))
        pages.during = { [views] in views?.choose(concert: false) }
        let came = await pages.comes(sight)
        XCTAssertFalse(came)
        XCTAssertEqual(pages.steps, ["rest"])
        XCTAssertFalse(views.concert)
    }

    /// Canvas SP-05: «дальше» and the next piece's name at the end of a piece alone, and none after the last.
    func testTheFootNamesTheNextPieceAtTheEndAlone() async throws {
        try lies("AB")
        await pieces.openProject(stack[0].url)
        XCTAssertNil(PolkaSightFoot.next(sight, atEnd: false))
        XCTAssertEqual(PolkaSightFoot.next(sight, atEnd: true), "B")
        XCTAssertNil(PolkaSightFoot.next(nil, atEnd: true), "with no stack behind the piece")
        await pieces.openProject(stack[1].url)
        XCTAssertNil(PolkaSightFoot.next(sight, atEnd: true))
    }

    func testAPieceNotOfTheStackHasNoNeighbours() async throws {
        try lies("ABC")
        await pieces.openProject(stack[2].url)
        stack.removeLast()
        views.choose(concert: true)
        XCTAssertNil(sight.next)
        sight.go(1)
        XCTAssertNil(sight.arriving)
    }

    func testAPieceThatDoesNotOpenIsPassedOverUntilSightReadingEnds() async throws {
        try lies("ABCD", lost: "BD")
        sight.begin { _ in XCTFail("it opens") }
        _ = try await comes()
        sight.go(1)
        _ = try await comes()
        XCTAssertEqual(open, "C")
        XCTAssertNil(pieces.failure, "another piece opened: nothing to tell")
        sight.go(1)
        let end = try await comes()
        XCTAssertNil(end)
        XCTAssertEqual(open, "C", "none after it: the piece stays")
        XCTAssertTrue(views.concert)
        XCTAssertNil(sight.next, "and it is promised no more")
        sight.go(-1)
        _ = try await comes()
        XCTAssertEqual([open, sight.next?.title], ["A", "C"])
        views.choose(concert: false)
        XCTAssertEqual(sight.next?.title, "B", "tried again the next time")
    }

    func testNothingToReadIsPassedOver() throws {
        try lies("ABCD", lost: "ABCD")
        let next = { (title: String, by: Int) in
            PolkaSightInTurn.neighbour(of: self.stack.first { $0.title == title }?.url, by: by, in: self.stack) { $0 != self.stack[1].url }?.title
        }
        XCTAssertEqual([next("A", 1), next("C", -1), next("D", 1), next("A", -1)], ["C", "A", nil, nil])
        unread = [stack[0].url]
        XCTAssertEqual(sight.start?.title, "B", "«Играть с листа» begins with the first that can be read")
        unread = Set(stack.map(\.url))
        XCTAssertNil(sight.start)
    }

    /// Outside sight-reading, and once it is left, a piece gives way to none by a turn.
    func testInTheUsualViewATurnNeverLeavesThePiece() async throws {
        try lies("AB")
        await pieces.openProject(stack[0].url)
        sight.go(1)
        XCTAssertNil(sight.arriving)
        sight.begin { _ in }
        _ = try await comes()
        sight.go(1)
        views.choose(concert: false)
        for _ in 0..<200 where open != "B" || pieces.opening { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertFalse(views.concert, "left on the way, the piece comes in the usual view")
        XCTAssertNil(sight.arriving)
    }
}
