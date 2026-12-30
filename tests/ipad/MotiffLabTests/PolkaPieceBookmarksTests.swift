import XCTest

@testable import MotiffLab

/// The bookmarks of the piece screen (`PolkaPieceBookmarks.swift`, `Marks/Bookmarks.swift`; canvas NT-02…NT-06; #1440): what a
/// row says of a phrase and of any other place; the flag puts any place in and takes it out, and «Вернуть» or the flag again
/// brings it back with its name; a place named goes in, a phrase named does not. music-core's own rules are its tests'.
@MainActor
final class PolkaPieceBookmarksTests: XCTestCase {
    private var kit: OpenedKitSession!
    private var session: PolkaPieceSession { kit.session }
    private var bookmarks: PolkaPieceBookmarks { session.phrases.bookmarks }
    /// The ticks of the flags the notes were given last.
    private var flags: [Double] = []
    /// The names of places the notes were given last, with where each starts and ends.
    private var names: [String] = []

    override func setUp() async throws {
        kit = try await OpenedKitSession.open(sound: false)
        (session.score.scorePage as? RecordingScorePage)?.called = { [weak self] command, argument in
            guard command == .bookmarks, let told = argument as? [String: Any] else { return }
            self?.flags = told["ticks"] as? [Double] ?? []
            self?.names = (told["names"] as? [[String: Any]] ?? []).map { "\($0["name"] ?? "") \($0["onset"] ?? "")-\($0["end"] ?? "")" }
        }
        await bookmarks.kept.load(piece: session.piece.id)
    }

    override func tearDown() async throws {
        kit.close()
        kit = nil
    }

    /// The second phrase, and a place inside the third that is no phrase.
    private var phrase: ScoreSelection {
        ScoreSelection(onset: kit.units[1].selectableOnset, end: kit.units[1].selectableEnd, firstBar: kit.units[1].firstBar, lastBar: kit.units[1].lastBar)
    }
    private var bars: ScoreSelection { ScoreSelection(onset: 6720, end: 8640, firstBar: 5, lastBar: 6) }

    private func spans() -> [Range<Double>] { bookmarks.entries.map(\.bookmark.ticks) }
    private func named(_ place: ScoreSelection, _ name: String) async throws {
        guard case .place(let asked) = bookmarks.asking(place) else { return XCTFail("a place that is no phrase is asked its own name") }
        bookmarks.name(asked, name)
        await until { self.bookmarks.name(of: place) == name }
        XCTAssertEqual(bookmarks.name(of: place), name)
    }

    /// Test 7, 1: a phrase and a place that is none, each by the flag: a flag in the notes and a row for both, from the piece's
    /// start, a number at the phrase alone and no name music-core wrote.
    func testTheFlagPutsAnyPlaceInTheListAndInTheNotes() async throws {
        await bookmarks.flip(bars)
        await bookmarks.flip(phrase)
        XCTAssertEqual(spans(), [phrase.onset..<phrase.end, bars.onset..<bars.end])
        XCTAssertEqual(bookmarks.entries.map(\.number), ["2", nil])
        XCTAssertEqual(bookmarks.entries.map(\.name), ["", ""], "the bars are not shown as a name")
        await until { self.flags.count == 2 }
        XCTAssertEqual(flags.sorted(), [phrase.onset, bars.onset])

        // Pressed twice before the first is answered, it is one press.
        async let first: Void = bookmarks.flip(bars)
        async let second: Void = bookmarks.flip(bars)
        _ = await (first, second)
        XCTAssertEqual(spans(), [phrase.onset..<phrase.end])
    }

    /// #1433: a place named stands in the notes by its name, without a flag; a touch of the name chooses the whole place. A phrase's
    /// bookmark keeps its flag, its name being the phrase's sign's; with the name taken away the place has its flag again.
    func testANamedPlaceStandsInTheNotesByItsNameAndATouchChoosesIt() async throws {
        await bookmarks.flip(phrase)
        try await named(bars, "трудный поворот")
        await until { self.names.count == 1 }
        XCTAssertEqual(names, ["трудный поворот 6720.0-8640.0"])
        XCTAssertEqual(flags, [phrase.onset])
        let spoken = try XCTUnwrap(bookmarks.placeNames.first?.spoken)
        XCTAssertTrue(spoken.contains("трудный поворот"), spoken)

        XCTAssertTrue(session.score.phraseSigns.tapped(.placeMark(bars.onset..<bars.end)))
        await until { self.session.score.selectionModel.selection?.onset == self.bars.onset }
        let chosen = session.score.selectionModel.selection
        XCTAssertEqual([chosen?.onset, chosen?.end], [bars.onset, bars.end])

        guard case .place(let asked) = bookmarks.asking(bars) else { return XCTFail("the place is asked its name") }
        bookmarks.name(asked, "")
        await until { self.names.isEmpty && self.flags.count == 2 }
        XCTAssertEqual(flags.sorted(), [phrase.onset, bars.onset])
    }

    /// Test 7, 2: named, taken out by the flag, and back with the name by «Вернуть»; so by the flag pressed there again.
    func testWhatTheFlagTookOutComesBackWithItsName() async throws {
        try await named(bars, "трудный поворот")
        XCTAssertEqual(spans().count, 1, "a place named goes to the bookmarks")
        for byFlag in [false, true] {
            await bookmarks.flip(bars)
            XCTAssertTrue(bookmarks.entries.isEmpty)
            XCTAssertEqual(session.told.notice?.offer, .putBookmarkBack)
            if byFlag { await bookmarks.flip(bars) } else { bookmarks.putBack() }
            await until { self.bookmarks.entries.count == 1 }
            XCTAssertEqual(bookmarks.entries.first?.name, "трудный поворот")
            XCTAssertNil(session.told.notice, "its way back is of no use any more")
        }
    }

    /// An older piece may have two over one place: the flag takes both out, and «Вернуть» brings both back as they were (E-bookmark-4).
    func testTwoBookmarksOverOnePlaceGoAndComeBackTogether() async throws {
        for title in ["первая", "вторая"] {
            let request = facadeRequest(["span": ["onset": Int(bars.onset), "end": Int(bars.end)], "title": title, "now": "2026-12-30T10:00:00Z"])
            _ = MusicCore.call(piece: session.piece.id, "bookmark.add", request)
        }
        await bookmarks.kept.reread()
        let two = bookmarks.kept.shelf
        XCTAssertEqual(bookmarks.entries.map(\.name), ["первая", "вторая"])
        await bookmarks.flip(bars)
        XCTAssertTrue(bookmarks.entries.isEmpty)
        bookmarks.putBack()
        await until { self.bookmarks.entries.count == 2 }
        XCTAssertEqual(bookmarks.kept.shelf, two)
    }

    /// A phrase's boundary moved and «Отменить» through the app's own steps: the phrase's bookmark goes and comes back with it, one
    /// that was on the bars the phrase came to lie on stays (music-core's rule: `BookmarksFacadeTests`).
    func testUndoOfABoundaryMovedPutsTheBookmarksBackWhereTheyStood() async throws {
        let first = kit.units[0]
        let half = ScoreSelection(onset: first.onset, end: 1440, firstBar: 1, lastBar: 2)
        await bookmarks.flip(half)
        await bookmarks.flip(ScoreSelection(onset: first.selectableOnset, end: first.selectableEnd, firstBar: first.firstBar, lastBar: first.lastBar))
        let before = Set(spans())
        XCTAssertEqual(before.count, 2)
        let moved = await session.score.phraseSigns.editPhrases(facadeRequest(["move": ["from": Int(first.end), "to": 1440]]))
        XCTAssertTrue(moved)
        await until { Set(self.spans()).count == 1 }
        XCTAssertEqual(Set(spans()), [half.onset..<half.end])
        let undone = await session.score.phraseSigns.stepPhraseEdit(redo: false)
        XCTAssertTrue(undone)
        await until { Set(self.spans()) == before }
        XCTAssertEqual(Set(spans()), before)
    }

    /// A name for a phrase is the phrase's and puts nothing in; its bookmark's row shows it, and taken out it leaves the phrase.
    func testAPhrasesNameIsItsOwn() async throws {
        guard case .name(let own) = bookmarks.asking(phrase) else { return XCTFail("the phrase is asked its name") }
        session.phrases.name(own, "тема")
        await until { self.session.score.selectionModel.phrases?.units[1].name == "тема" }
        XCTAssertTrue(bookmarks.entries.isEmpty)
        await bookmarks.flip(phrase)
        let entry = try XCTUnwrap(bookmarks.entries.first)
        XCTAssertEqual([entry.number, entry.name], ["2", "тема"])
        guard case .name = bookmarks.renaming(entry) else { return XCTFail("«Переименовать» names the phrase") }
        bookmarks.remove(entry)
        await until { self.bookmarks.entries.isEmpty }
        XCTAssertEqual(session.score.selectionModel.phrases?.units.map(\.name), ["", "тема", ""])
    }

    /// The name taken away in «Переименовать»: the place stays in the bookmarks, by its bars.
    func testANameTakenAwayLeavesTheBookmark() async throws {
        try await named(bars, "трудный поворот")
        let entry = try XCTUnwrap(bookmarks.entries.first)
        guard case .place(let asked) = bookmarks.renaming(entry) else { return XCTFail("its own name is asked") }
        XCTAssertEqual(asked.name, "трудный поворот")
        bookmarks.name(asked, "")
        await until { self.bookmarks.entries.first?.name == "" }
        XCTAssertEqual(bookmarks.entries.map(\.name), [""])
    }

    /// Test 7, 3: a row touched takes its whole place in work.
    func testARowTakesItsPlace() async throws {
        await bookmarks.flip(bars)
        bookmarks.choose(try XCTUnwrap(spans().first))
        await until { self.session.score.selectionModel.selection?.onset == self.bars.onset }
        XCTAssertEqual(session.score.selectionModel.selection?.end, bars.end)
    }

    func testARowAndItsNoticeInWords() throws {
        let text = UIText.of("ru")
        let phrases = try XCTUnwrap(PiecePhrases(answer: KitPiece.phrasesAnswer(ends: [7680, 15360])))
        func entry(_ title: String, named: Bool, own: PhrasePlace?, _ address: BarSpan) throws -> PolkaBookmarkEntry {
            let answer: [String: Any] = ["id": "b", "title": title, "named": named, "span": ["onset": 0, "end": 480], "bars": ["first": 1, "last": 1]]
            return PolkaBookmarkEntry(bookmark: try XCTUnwrap(Bookmark(answer: answer)), own: own, address: address)
        }
        let second = try entry("такты 5–8", named: false, own: phrases.place(phrase: 2, part: nil), BarSpan(5, 8))
        XCTAssertEqual(second.spoken(text), "Фраза 2, такты 5–8")
        XCTAssertEqual(second.removed(text).text, "Фраза 2 убрана из закладок")
        let turn = try entry("трудный поворот", named: true, own: nil, BarSpan(32, 34))
        XCTAssertEqual(turn.spoken(text), "трудный поворот, такты 32–34")
        XCTAssertEqual(turn.removed(text).text, "трудный поворот: убрано из закладок")
        let bare = try entry("такты 10–12", named: false, own: nil, BarSpan(10, 12)).removed(text)
        XCTAssertEqual(bare.text, "10–12: убрано из закладок")
        XCTAssertEqual(bare.spoken, "такты 10–12: убрано из закладок")
    }
}
