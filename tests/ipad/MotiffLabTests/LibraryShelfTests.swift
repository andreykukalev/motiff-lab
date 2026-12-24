import XCTest
import UIKit
@testable import MotiffLab

/// The library's search, filters and order (version 0.2), held to the web app's rules (archive/web/src/MotiffLab.Web/Projects/
/// LibraryShelf.cs and archive/web/tests/e2e/library.spec.mjs): letter case and accents do not matter, every word searched must be
/// found, one composer and one tag filter whatever their case, the title and composer orders follow the language, and
/// tags are cleaned and kept once as music-core keeps them. The tabs, the index at the list's edge, the playlists and the
/// composers offered while typing follow the approved library screens (ux-prototype/v2, lib-1 and lib-4).
final class LibraryShelfTests: XCTestCase {
    private let english = Locale(identifier: "en")

    private func entry(
        _ title: String, _ composer: String? = nil, _ tags: [String] = [], on playlists: [String] = [], opened: Double = 0
    ) -> LibraryEntry {
        LibraryEntry(url: URL(fileURLWithPath: "/pieces/\(title).motiff.json"), project: "p_" + title, title: title, composer: composer, tags: tags,
                     playlists: playlists, modified: Date(timeIntervalSince1970: opened))
    }

    private var shelf: [LibraryEntry] {
        [
            entry("Waltz sketch", nil, ["Exam"], on: ["Recital"], opened: 5),
            entry("Für Elise, opening", "Ludwig van Beethoven", on: ["Recital", "Разучиваю"], opened: 3),
            entry("Ode to Joy, theme", "Ludwig van Beethoven", ["exam"], opened: 9),
            entry("Ёжик в тумане", "Норштейн", opened: 1),
            entry("Йога", opened: 2),
        ]
    }

    private func titles(_ query: LibraryQuery) -> [String] {
        LibraryShelf.apply(shelf, query, locale: english).map(\.title)
    }

    func off_testSearchIgnoresLetterCaseAndAccents() {
        XCTAssertEqual(titles(LibraryQuery(search: "fur elise")), ["Für Elise, opening"])
        XCTAssertEqual(titles(LibraryQuery(search: "FÜR")), ["Für Elise, opening"])
        XCTAssertEqual(titles(LibraryQuery(search: "ежи")), ["Ёжик в тумане"])
        XCTAssertEqual(titles(LibraryQuery(search: "иога")), ["Йога"])
        XCTAssertEqual(LibraryShelf.fold("Für Élise Ёлка й"), "fur elise елка и")
    }

    func off_testEveryWordIsFoundInTheTitleComposerOrTags() {
        XCTAssertEqual(titles(LibraryQuery(search: "beethoven ode")), ["Ode to Joy, theme"])
        XCTAssertEqual(titles(LibraryQuery(search: "exam")), ["Ode to Joy, theme", "Waltz sketch"])
        XCTAssertEqual(titles(LibraryQuery(search: "nothing like this")), [])
        XCTAssertFalse(LibraryQuery(search: "   ").narrows)
        XCTAssertTrue(LibraryQuery(tag: "Exam").narrows)
    }

    func off_testOneComposerAndOneTagFilterWhateverTheirCase() {
        XCTAssertEqual(titles(LibraryQuery(composer: "ludwig van beethoven")), ["Für Elise, opening", "Ode to Joy, theme"])
        XCTAssertEqual(titles(LibraryQuery(tag: "EXAM")), ["Ode to Joy, theme", "Waltz sketch"])
        XCTAssertEqual(titles(LibraryQuery(composer: "Ludwig van Beethoven", tag: "Exam")), ["Ode to Joy, theme"])
        XCTAssertEqual(LibraryQuery(search: "x", sort: .composer, composer: "A", tag: "B").cleared, LibraryQuery(sort: .composer))
    }

    func off_testTheListIsOrderedByTheColumnChosenEitherWay() {
        let byTitle = ["Für Elise, opening", "Ode to Joy, theme", "Waltz sketch", "Ёжик в тумане", "Йога"]
        XCTAssertEqual(titles(LibraryQuery()), byTitle)
        XCTAssertEqual(titles(LibraryQuery().sorted(by: .title)), byTitle.reversed())
        XCTAssertEqual(titles(LibraryQuery(sort: .composer)), ["Für Elise, opening", "Ode to Joy, theme", "Ёжик в тумане", "Waltz sketch", "Йога"])
        XCTAssertEqual(titles(LibraryQuery(sort: .recent)), ["Ode to Joy, theme", "Waltz sketch", "Für Elise, opening", "Йога", "Ёжик в тумане"])
        XCTAssertEqual(LibraryQuery(sort: .title, ascending: false).sorted(by: .recent), LibraryQuery(sort: .recent))
    }

    /// «Продолжить» and the piece the app opens on (spec library-on-call §1, §3): the piece opened goes first, once; at most
    /// nine are kept; the cards are those on the shelf, without the piece open, at most eight; a file gone leaves the list.
    func off_testThePiecesOpenedLastAreKeptOnceTheLastFirst() {
        let day = Date(timeIntervalSince1970: 86_400)
        var list: [RecentPiece] = []
        for name in ["Waltz sketch", "Йога", "Waltz sketch"] { list = RecentPieces.opening("\(name).motiff.json", pdf: false, at: day, in: list) }
        XCTAssertEqual(list.map(\.file), ["Waltz sketch.motiff.json", "Йога.motiff.json"])
        list = RecentPieces.opening("Йога.motiff.json", pdf: true, at: day.addingTimeInterval(60), in: list)
        XCTAssertEqual(list.first, RecentPiece(file: "Йога.motiff.json", opened: day.addingTimeInterval(60), pdf: true), "in the view it showed last")
        let many = (0..<12).reduce(into: [RecentPiece]()) { kept, index in kept = RecentPieces.opening("Piece \(index).motiff.json", pdf: false, at: day, in: kept) }
        XCTAssertEqual(many.count, RecentPieces.kept)
        XCTAssertEqual(many.first?.file, "Piece 11.motiff.json")

        let opened = ["Ode to Joy, theme", "Gone", "Waltz sketch", "Für Elise, opening"].reduce(into: [RecentPiece]()) { kept, title in
            kept = RecentPieces.opening("\(title).motiff.json", pdf: false, at: day, in: kept)
        }
        let cards = RecentPieces.continuing(opened, entries: shelf, open: URL(fileURLWithPath: "/pieces/Für Elise, opening.motiff.json"))
        XCTAssertEqual(cards.map(\.entry.title), ["Waltz sketch", "Ode to Joy, theme"], "on the shelf, without the piece open")
        XCTAssertEqual(RecentPieces.continuing(opened, entries: shelf, open: nil).count, 3)
        let full = (0..<12).map { entry("Piece \($0)") }
        XCTAssertEqual(RecentPieces.continuing(many, entries: full, open: nil).count, RecentPieces.shown)
        XCTAssertEqual(RecentPieces.existing(opened, files: ["Waltz sketch.motiff.json"]).map(\.file), ["Waltz sketch.motiff.json"])
    }

    /// The list is kept on the device, one for each environment's folder (the lead's decision 2).
    func off_testThePiecesOpenedLastAreKeptForEachFolder() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "LibraryShelfTests"))
        defaults.removePersistentDomain(forName: "LibraryShelfTests")
        defer { defaults.removePersistentDomain(forName: "LibraryShelfTests") }
        let main = URL(fileURLWithPath: "/app/Documents", isDirectory: true)
        let test = main.appendingPathComponent("Test", isDirectory: true)
        let list = [RecentPiece(file: "A.motiff.json", opened: Date(timeIntervalSince1970: 0), pdf: false)]
        RecentPieces.save(list, main, to: defaults)
        XCTAssertEqual(RecentPieces.load(main, from: defaults), list)
        XCTAssertEqual(RecentPieces.load(test, from: defaults), [], "Test keeps its own")
        defaults.set(Data("not json".utf8), forKey: RecentPieces.key(test))
        XCTAssertEqual(RecentPieces.load(test, from: defaults), [], "a list that cannot be read is none")
    }

    func off_testTheIndexIsThinnedWithDotsToTheLinesItsRoomHoldsTheOtherAlphabetFirst() {
        let both = [LibraryShelf.cyrillic, LibraryShelf.latin]
        let whole = LibraryShelf.indexMarks(both, lines: 60)
        XCTAssertEqual(whole.map(\.letter), LibraryShelf.cyrillic + LibraryShelf.latin, "every letter while they fit")
        XCTAssertTrue(whole.allSatisfy(\.drawn))

        // 54 letters in 50 lines (B-58): the second alphabet at every third letter, a dot between two, its last kept.
        let thinned = LibraryShelf.indexMarks(both, lines: 50)
        XCTAssertEqual(Array(thinned.prefix(LibraryShelf.cyrillic.count)).map(\.letter), LibraryShelf.cyrillic, "the first alphabet whole")
        let latin = Array(thinned.dropFirst(LibraryShelf.cyrillic.count))
        XCTAssertEqual(latin.filter(\.drawn).map(\.letter), ["A", "D", "G", "J", "M", "P", "S", "V", "Y", "Z"])
        XCTAssertEqual(Array(latin.prefix(3)), [
            LibraryIndexMark(letter: "A", drawn: true), LibraryIndexMark(letter: "B", drawn: false), LibraryIndexMark(letter: "D", drawn: true),
        ], "a dot leads to the first letter left out")
        XCTAssertEqual(latin.suffix(2).map(\.drawn), [true, true], "no dot between neighbours")
        XCTAssertLessThanOrEqual(thinned.count, 50)

        // Less room still (the keyboard up): both thinned until they fit.
        for lines in [40, 30, 20, 12] {
            let marks = LibraryShelf.indexMarks(both, lines: lines)
            XCTAssertLessThanOrEqual(marks.count, lines, "\(lines) lines")
            XCTAssertEqual([marks.first?.letter, marks.last?.letter], ["А", "Z"], "the ends stay")
            XCTAssertEqual(Set(marks.map(\.letter)).count, marks.count, "each line its own letter")
        }
        XCTAssertEqual(LibraryShelf.indexMarks([LibraryShelf.latin], lines: 0).filter(\.drawn).map(\.letter), ["A", "Z"],
                       "no room at all: the ends and a dot, never an endless thinning")
    }

    func off_testTheIndexLeadsToTheFirstTitleUnderOrAfterItsLetter() {
        let byTitle = LibraryShelf.apply(shelf + [entry("Élégie")], LibraryQuery(), locale: english)
        let initials = byTitle.map(\.initial)
        XCTAssertEqual(initials, ["E", "F", "O", "W", "Е", "И"])
        XCTAssertEqual(LibraryShelf.indexAlphabets(initials, language: "en"), [LibraryShelf.latin, LibraryShelf.cyrillic])
        XCTAssertEqual(LibraryShelf.indexAlphabets(initials, language: "ru"), [LibraryShelf.cyrillic, LibraryShelf.latin],
                       "the interface language's alphabet first")
        XCTAssertFalse(LibraryShelf.cyrillic.contains("Й"))
        XCTAssertEqual(LibraryShelf.indexAlphabets(["A"], language: "en"), [LibraryShelf.latin], "the other only when a title needs it")
        XCTAssertEqual(LibraryShelf.indexAlphabets(["A"], language: "ru"), [LibraryShelf.cyrillic, LibraryShelf.latin])
        XCTAssertEqual(LibraryShelf.target("E", in: initials, locale: english), 0)
        XCTAssertEqual(LibraryShelf.target("P", in: initials, locale: english), 3)
        XCTAssertEqual(LibraryShelf.target("И", in: initials, locale: english), 5)
        XCTAssertNil(LibraryShelf.target("A", in: [], locale: english))
    }

    /// The panel's «По композитору» (spec library-on-call §2): each composer once whatever its letter case, by surname, their
    /// pieces from A, and the pieces without one last.
    func off_testByComposerGroupsThePiecesUnderTheirComposerAndThoseWithoutOneLast() {
        let sections = LibraryShelf.byComposer(shelf + [entry("Moonlight", "ludwig van beethoven")], locale: english)
        XCTAssertEqual(sections.map(\.composer), ["Ludwig van Beethoven", "Норштейн", nil])
        XCTAssertEqual(sections[0].pieces.map(\.title), ["Für Elise, opening", "Moonlight", "Ode to Joy, theme"])
        XCTAssertEqual(sections[2].pieces.map(\.title), ["Waltz sketch", "Йога"])
        XCTAssertEqual(sections.map(\.id), ["Ludwig van Beethoven", "Норштейн", ""])
        XCTAssertEqual(LibraryShelf.byComposer([], locale: english), [])
    }

    /// Answer 9 of build 1.20 (canvas B-60): composers are filed by surname wherever they are listed (the groups of «По
    /// композитору», the list's order by composer, the composer filter): the part before a comma, else the last word, so
    /// «ван» is not it; one word is itself; two of one surname by the whole name. The group keeps the name as written.
    func off_testComposersAreOrderedBySurnameAndKeepTheirWholeName() {
        XCTAssertEqual(LibraryShelf.surname("Людвиг ван Бетховен"), "Бетховен")
        XCTAssertEqual(LibraryShelf.surname("Бах, Иоганн Себастьян"), "Бах")
        XCTAssertEqual(LibraryShelf.surname("Жан-Филипп Рамо"), "Рамо")
        XCTAssertEqual(LibraryShelf.surname("Норштейн"), "Норштейн")
        let russian = Locale(identifier: "ru")
        let pieces = [
            entry("Менуэт", "Кристиан Петцольд"),
            entry("Прелюдия", "Иоганн Себастьян Бах"),
            entry("К Элизе", "Людвиг ван Бетховен"),
            entry("Ария", "Бах, Иоганн Кристоф"),
            entry("Вальс"),
        ]
        let composers = ["Бах, Иоганн Кристоф", "Иоганн Себастьян Бах", "Людвиг ван Бетховен", "Кристиан Петцольд"]
        XCTAssertEqual(LibraryShelf.composers(pieces, locale: russian), composers, "Бах, Бетховен, Петцольд; two Bachs by the whole name")
        XCTAssertEqual(LibraryShelf.byComposer(pieces, locale: russian).map(\.composer), composers + [nil])
        XCTAssertEqual(LibraryShelf.apply(pieces, LibraryQuery(sort: .composer), locale: russian).map(\.title),
                       ["Ария", "Прелюдия", "К Элизе", "Менуэт", "Вальс"])
    }

    func off_testThePiecesTabListsThemSearchedFilteredAndOrdered() {
        let all = LibraryPage.of(shelf, LibraryQuery(), tab: .all, picked: nil, locale: english)
        XCTAssertEqual(all.pieces.map(\.title), ["Für Elise, opening", "Ode to Joy, theme", "Waltz sketch", "Ёжик в тумане", "Йога"])
        XCTAssertTrue(all.indexed)
        XCTAssertNil(all.groups)
        let recent = LibraryPage.of(shelf, LibraryQuery(sort: .recent), tab: .all, picked: nil, locale: english)
        XCTAssertEqual(recent.pieces.map(\.title), ["Ode to Joy, theme", "Waltz sketch", "Für Elise, opening", "Йога", "Ёжик в тумане"], "«Недавние» by Opened")
        XCTAssertFalse(recent.indexed)
        XCTAssertEqual(LibraryPage.of(shelf, LibraryQuery(composer: "Норштейн"), tab: .all, picked: nil, locale: english).pieces.map(\.title), ["Ёжик в тумане"])
        XCTAssertTrue(LibraryPage.of([], LibraryQuery(), tab: .all, picked: nil, locale: english).isEmpty)
    }

    /// The playlists of the library's playlists file (v1.7 p-4): an empty one too, with 0; a piece saved only online
    /// not counted; a search keeps those with a piece it finds; a playlist open in the player's own order by default.
    func off_testThePlaylistsTabCountsEachPlaylistsPiecesAndOpensOne() {
        XCTAssertEqual(LibraryShelf.playlists(shelf, locale: english), ["Recital", "Разучиваю"])
        let playlists = [
            ShelfPlaylist(id: "list_r", name: "Recital", pieces: ["p_Für Elise, opening", "p_online only", "p_Waltz sketch"]),
            ShelfPlaylist(id: "list_y", name: "Разучиваю", pieces: ["p_Für Elise, opening"]),
            ShelfPlaylist(id: "list_e", name: "Empty", pieces: []),
        ]
        let rows = LibraryShelf.playlistRows(playlists, shelf, searching: false, locale: english)
        XCTAssertEqual(rows.map(\.name), ["Empty", "Recital", "Разучиваю"])
        XCTAssertEqual(rows.map(\.count), [0, 2, 1])
        XCTAssertEqual(rows[1].order, playlists[0].pieces)
        let tab = LibraryPage.of(shelf, LibraryQuery(), tab: .playlists, picked: nil, playlists: playlists, locale: english)
        XCTAssertEqual(tab.groups, rows)
        let searched = LibraryPage.of(shelf, LibraryQuery(search: "waltz"), tab: .playlists, picked: nil, playlists: playlists, locale: english)
        XCTAssertEqual(searched.groups?.map(\.name), ["Recital"])
        let picked = LibraryPage.of(shelf, LibraryQuery(sort: .own), tab: .playlists, picked: rows[1], playlists: playlists, locale: english)
        XCTAssertEqual(picked.pieces.map(\.title), ["Für Elise, opening", "Waltz sketch"], "in the player's order")
        XCTAssertNil(picked.groups)
        let reordered = LibraryGroup(name: "Recital", count: 2, playlist: "list_r", order: ["p_Waltz sketch", "p_Für Elise, opening"])
        XCTAssertEqual(LibraryPage.of(shelf, LibraryQuery(sort: .own), tab: .playlists, picked: reordered, locale: english).pieces.map(\.title), ["Waltz sketch", "Für Elise, opening"])
        XCTAssertEqual(LibraryPage.of(shelf, LibraryQuery(), tab: .playlists, picked: reordered, locale: english).pieces.map(\.title), ["Für Elise, opening", "Waltz sketch"], "by title")
        XCTAssertTrue(LibraryPage.of([], LibraryQuery(), tab: .playlists, picked: nil, locale: english).isEmpty)
        XCTAssertEqual(LibraryTab.allCases, [.all, .playlists], "«Пьесы | Плейлисты» (spec library-on-call §3)")
    }

    /// «Нет на этом iPad» (#479; a section at the end of the pieces since spec library-on-call §3): its projects searched as
    /// the pieces are and listed from A.
    func off_testThePiecesSavedOnlineAreSearchedAndListedFromA() {
        let online = [
            OnlineProject(id: "p_2", fileName: "Waltz sketch.mid"),
            OnlineProject(id: "p_1", fileName: "Für Elise.musicxml"),
            OnlineProject(id: "p_3", fileName: ""),
        ]
        XCTAssertEqual(LibraryShelf.online(online, search: "", locale: english).map(\.title), ["Für Elise", "p_3", "Waltz sketch"])
        XCTAssertEqual(LibraryShelf.online(online, search: "fur", locale: english).map(\.id), ["p_1"])
        XCTAssertEqual(LibraryShelf.online(online, search: "nothing", locale: english), [])
    }

    /// The properties' title starts as the piece is named (#479); kept as it starts, it stays the file's own.
    func off_testATitleThePropertiesStartWithIsNotFixedAsThePlayers() {
        XCTAssertNil(LibraryShelf.playersTitle("Waltz sketch", file: "Waltz sketch"))
        XCTAssertNil(LibraryShelf.playersTitle("  Waltz   sketch ", file: "Waltz sketch"))
        XCTAssertNil(LibraryShelf.playersTitle("   ", file: "Waltz sketch"))
        XCTAssertEqual(LibraryShelf.playersTitle("My  waltz", file: "Waltz sketch"), "My waltz")
    }

    func off_testOnePlaylistFiltersAndSearchFindsItsName() {
        XCTAssertEqual(titles(LibraryQuery(playlist: "RECITAL")), ["Für Elise, opening", "Waltz sketch"])
        XCTAssertEqual(titles(LibraryQuery(search: "разучив")), ["Für Elise, opening"])
        let kept = LibraryShelf.kept(LibraryQuery(playlist: "recital"), composers: [], tags: [], playlists: ["Recital"])
        XCTAssertEqual(kept.playlist, "Recital")
        XCTAssertNil(LibraryShelf.kept(LibraryQuery(playlist: "gone"), composers: [], tags: [], playlists: ["Recital"]).playlist)
        XCTAssertTrue(LibraryQuery(playlist: "Recital").narrows)
        XCTAssertNil(LibraryQuery(playlist: "Recital").cleared.playlist)
    }

    func off_testComposersInTheLibraryAreOfferedWhileTyping() {
        XCTAssertEqual(LibraryShelf.composerSuggestions("bee", ["Bach", "Ludwig van Beethoven"]), ["Ludwig van Beethoven"])
        XCTAssertEqual(LibraryShelf.composerSuggestions("BACH", ["Bach"]), [])
        XCTAssertEqual(LibraryShelf.composerSuggestions(" ", ["Bach"]), [])
    }

    func off_testTheShelfsComposersAndTagsAreListedOnce() {
        XCTAssertEqual(LibraryShelf.tags(shelf, locale: english), ["Exam"])
        XCTAssertEqual(LibraryShelf.composers(shelf, locale: english), ["Ludwig van Beethoven", "Норштейн"])
        let kept = LibraryShelf.kept(LibraryQuery(composer: "ludwig van beethoven", tag: "gone"), composers: ["Ludwig van Beethoven"], tags: ["Exam"])
        XCTAssertEqual(kept, LibraryQuery(composer: "Ludwig van Beethoven"))
    }

    /// Kit rules of 22.12, over brief 7.22 item 5: the library's column lists the three most used tags, the rest stand behind «Все теги».
    func off_testTheColumnListsTheThreeTagsOnMostPiecesAndTheOneChosen() {
        let pieces = [
            entry("One", nil, ["Jazz", "baroque", "Exam", "Waltzes", "Scales"]),
            entry("Two", nil, ["jazz", "Baroque", "exam"]),
            entry("Three", nil, ["Jazz", "Études"]),
        ]
        let byUse = LibraryShelf.tagsByUse(pieces, locale: english)
        // Three pieces, two, two, then those on one piece, each run in the language's order, whatever the letter case.
        XCTAssertEqual(byUse, ["Jazz", "baroque", "Exam", "Études", "Scales", "Waltzes"])
        XCTAssertEqual(LibraryShelf.columnTagCount, 3)
        XCTAssertEqual(LibraryShelf.columnTags(byUse, chosen: nil), ["Jazz", "baroque", "Exam"])
        XCTAssertEqual(LibraryShelf.columnTags(byUse, chosen: "exam"), ["Jazz", "baroque", "Exam"], "one of the three: listed once")
        XCTAssertEqual(LibraryShelf.columnTags(byUse, chosen: "waltzes"), ["Jazz", "baroque", "Exam", "Waltzes"],
                       "the tag shown stays in the column while it is chosen")
        XCTAssertEqual(LibraryShelf.columnTags(byUse, chosen: "gone"), ["Jazz", "baroque", "Exam"])
        XCTAssertEqual(LibraryShelf.columnTags(["Exam"], chosen: nil), ["Exam"], "fewer than three: all of them")
        XCTAssertEqual(LibraryShelf.tagsByUse([], locale: english), [])
    }

    func off_testTagsAreCleanedAndKeptOnce() {
        XCTAssertEqual(LibraryShelf.clean("  Grade \t 5 \n"), "Grade 5")
        XCTAssertNil(LibraryShelf.clean("   "))
        XCTAssertEqual(LibraryShelf.adding(" exam ", to: ["Exam"]), ["Exam"])
        XCTAssertEqual(LibraryShelf.adding("waltzes", to: ["Exam"], library: ["Waltzes"]), ["Exam", "Waltzes"])
        XCTAssertEqual(LibraryShelf.adding("  ", to: ["Exam"]), ["Exam"])
        XCTAssertEqual(LibraryShelf.suggestions(["Exam", "Waltzes", "Scales"], excluding: ["exam"], typed: "al"), ["Waltzes", "Scales"])
        XCTAssertEqual(LibraryShelf.suggestions(["Exam", "Waltzes"], excluding: [], typed: ""), ["Exam", "Waltzes"])
    }
}

/// A piece's title, composer, tags and playlists written into its project file through music-core (`project.metadata`
/// on piece 0, facade contract 12): what the player sets is kept, cleaned, and shown before what the score says, which
/// comes back when the player's is cleared; the file keeps its date, so the piece keeps its place on the shelf.
final class PieceDetailsFileTests: XCTestCase {
    /// The kit's piece open in music-core and its project file written to a temporary place; the caller closes the one
    /// and removes the other.
    private func openWithItsFile(_ name: String) throws -> (piece: Int32, url: URL) {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let opened = try XCTUnwrap(facadeObject(MusicCore.open(fileName: example.fileName, data: example.data)))
        let piece = Int32(opened["piece"] as? Int ?? 0)
        XCTAssertGreaterThan(piece, 0, "\(opened)")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name)-\(UUID().uuidString).motiff.json")
        try Data(MusicCore.call(piece: piece, "project.save").utf8).write(to: url)
        return (piece, url)
    }

    func off_testThePlayersDetailsAreWrittenIntoTheProjectFileAndTheFilesComeBack() async throws {
        let (piece, url) = try openWithItsFile("details")
        defer {
            MusicCore.close(piece: piece)
            try? FileManager.default.removeItem(at: url)
        }
        let dated = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: dated], ofItemAtPath: url.path)

        let readBefore = await PieceSummary.read(url)
        let before = try XCTUnwrap(readBefore)
        XCTAssertEqual(before.title, "Für Elise")
        XCTAssertEqual(before.titleFrom, "file")
        XCTAssertEqual(before.composer, "L. van Beethoven")
        XCTAssertNil(before.playersTitle)

        try await PieceDetailsFile.save(url, title: "My Elise", composer: nil, tags: [" exam ", "Exam", "Grade  5"])
        let readAfter = await PieceSummary.read(url)
        let after = try XCTUnwrap(readAfter)
        XCTAssertEqual(after.playersTitle, "My Elise")
        XCTAssertEqual(after.composerFrom, "file")
        XCTAssertEqual(after.tags, ["exam", "Grade 5"])
        XCTAssertEqual(after.playlists, [], "the playlists are the library's playlists file (v1.7 p-4)")
        XCTAssertEqual(try url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, dated)
        let readFromFile = await PieceDetailsFile.fromFile(url)
        let fromFile = try XCTUnwrap(readFromFile)
        XCTAssertEqual(fromFile.title, "Für Elise")

        try await PieceDetailsFile.save(url, title: nil, composer: "Beethoven", tags: [])
        let readCleared = await PieceSummary.read(url)
        let cleared = try XCTUnwrap(readCleared)
        XCTAssertEqual(cleared.title, "Für Elise")
        XCTAssertEqual(cleared.titleFrom, "file")
        XCTAssertEqual(cleared.playersComposer, "Beethoven")
        XCTAssertEqual(cleared.tags, [])
        XCTAssertEqual(cleared.playlists, [])
    }

    /// The details of a piece open on the screen are set on the piece itself («Ещё» → «Сведения о пьесе»): the piece's own
    /// next save keeps them, where details written into the file alone would be taken back by it.
    func off_testTheDetailsOfAnOpenPieceStayThroughItsOwnSave() async throws {
        let (piece, url) = try openWithItsFile("details-open")
        defer {
            MusicCore.close(piece: piece)
            try? FileManager.default.removeItem(at: url)
        }

        try await PieceDetailsFile.save(url, open: piece, title: "My Elise", composer: "Beethoven", tags: ["exam"])
        // The screen's save as the piece is left (PolkaPieceSession.disappeared).
        try await ProjectFiles.save(piece: piece, to: url)
        let read = await PieceSummary.read(url)
        let after = try XCTUnwrap(read)
        XCTAssertEqual(after.playersTitle, "My Elise")
        XCTAssertEqual(after.playersComposer, "Beethoven")
        XCTAssertEqual(after.tags, ["exam"])
    }

    /// A project summary as music-core answers it, with the fields the source icons read.
    private func summary(hasNotes: Bool, readFrom: String? = nil, _ originals: [(id: String, kind: String)] = []) throws -> PieceSummary {
        var project: [String: Any] = ["hasNotes": hasNotes, "originals": originals.map { ["id": $0.id, "kind": $0.kind, "kept": "file"] }]
        if let readFrom { project["readFrom"] = readFrom }
        let answer = try JSONSerialization.data(withJSONObject: ["project": project])
        return try XCTUnwrap(PieceSummary(answer: String(decoding: answer, as: UTF8.self)))
    }

    func off_testTheSourceIconsShowOnlyWhatThePieceHasInAFixedOrder() throws {
        // v0.5.6, #533 section 10: PDF, notes, recording, then the others, only what the piece has.
        XCTAssertEqual(LibrarySource.of(try summary(hasNotes: false, [("src_pdf", "pdf")])), [.pdf], "PDF only")
        XCTAssertEqual(LibrarySource.of(try summary(hasNotes: true, [("src_pdf", "pdf")])), [.pdf, .notes], "PDF and its notes")
        XCTAssertEqual(LibrarySource.of(try summary(hasNotes: true, [("v_1", "audio"), ("src_pdf", "pdf"), ("v_2", "audio")])), [.pdf, .notes, .recording], "and a recording, once")
        XCTAssertEqual(LibrarySource.of(try summary(hasNotes: true, [("src_file", "midi")])), [.notes], "the file of the notes is the notes")
        XCTAssertEqual(LibrarySource.of(try summary(hasNotes: true, [("src_file", "musicxml"), ("v_1", "midi")])), [.notes, .midi])
        XCTAssertEqual(LibrarySource.of(try summary(hasNotes: false, [("src_pdf", "images")])), [.photos])
        XCTAssertEqual(LibrarySource.of(try summary(hasNotes: true)), [.notes], "a heard recording keeps no sound")
        XCTAssertEqual(LibrarySource.of(try summary(hasNotes: true, readFrom: "p_pdf")), [.pdf, .notes])
        XCTAssertEqual(LibrarySource.of(nil), [])
    }

    /// v1.13 library-cards (plan item 2): a line shows, from the summary music-core reads and nothing new in the file, whether
    /// the notes were recognised (from pages or a recording), the player's marks and drafts, in a fixed order with the guitar's
    /// last (GTR-18); a guitar draft is not counted again as a draft.
    func off_testALineShowsRecognisedNotesMarksAndDraftsFromTheSummary() throws {
        func read(_ project: [String: Any], drafts: [[String: Any]]? = nil) throws -> PieceSummary {
            var answer: [String: Any] = ["project": project]
            if let drafts { answer["drafts"] = drafts }
            let json = try JSONSerialization.data(withJSONObject: answer)
            return try XCTUnwrap(PieceSummary(answer: String(decoding: json, as: UTF8.self)))
        }
        let scanned = try read(["hasNotes": true, "origin": "scanned", "readFrom": "p_pdf", "marks": 3])
        XCTAssertEqual(scanned.marks, 3)
        XCTAssertEqual(LibrarySource.of(scanned), [.pdf, .notes, .scanned, .marks])
        let heard = try read(["hasNotes": true, "origin": "transcribed", "guitar": true], drafts: [["id": "d_1"], ["id": "d_2", "guitar": ["level": "melody"]]])
        XCTAssertEqual(heard.drafts, 1, "the guitar draft has its own mark")
        XCTAssertEqual(LibrarySource.of(heard), [.notes, .heard, .drafts, .guitar])
        let onlyGuitar = try read(["hasNotes": true, "guitar": true], drafts: [["id": "d_2", "guitar": ["level": "melody"]]])
        XCTAssertEqual(LibrarySource.of(onlyGuitar), [.notes, .guitar])
        XCTAssertEqual(LibrarySource.of(try read(["hasNotes": true, "marks": 0])), [.notes], "nothing marked, nothing shown")
    }

    /// v1.13 library-cards: «Открыта» is when the piece was last opened as its file says (`lastOpened`, written at each save,
    /// also on another device), else the file's date.
    func off_testALineSaysWhenThePieceWasOpenedFromItsFile() throws {
        let json = try JSONSerialization.data(withJSONObject: ["project": ["hasNotes": true, "lastOpened": "2026-11-15T08:00:00.0000000+00:00"]])
        let summary = try XCTUnwrap(PieceSummary(answer: String(decoding: json, as: UTF8.self)))
        let opened = try XCTUnwrap(summary.opened)
        XCTAssertEqual(opened, ISO8601DateFormatter().date(from: "2026-11-15T08:00:00Z"))
        let saved = Date(timeIntervalSince1970: 0)
        let url = URL(fileURLWithPath: "/p/a.motiff.json")
        XCTAssertEqual(LibraryEntry.of(ProjectFiles.Entry(url: url, modified: saved), summary).modified, opened)
        XCTAssertEqual(LibraryEntry.of(ProjectFiles.Entry(url: url, modified: saved), nil).modified, saved, "unread: the file's date")
    }
}
