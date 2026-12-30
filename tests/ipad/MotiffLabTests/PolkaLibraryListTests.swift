import XCTest
@testable import MotiffLab

/// What the library of «Полка» lists (brief 4.1.4–4.1.6, 6.8.2; PolkaLibraryList): the search finds a piece whatever the
/// letter case and the accents, «е» finds «ё», every word typed must be found; by title they stand in one sheet, by
/// composer from 20 pieces found under each composer (those without one last; kit rules, «Группы»), and
/// by when they were opened at any count (Andrei's answer 10 of 17.12); the index at the list's edge says each letter's
/// pieces and the letter at the top; while a filter narrows and nothing is found, it says how many the search alone finds
/// (B-143); and a library of 201 pieces is listed well within a key's 100 ms.
final class PolkaLibraryListTests: XCTestCase {
    private let russian = Locale(identifier: "ru")
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    private func entry(_ title: String, _ composer: String? = nil, _ tags: [String] = [], daysAgo: Double = 30) -> LibraryEntry {
        LibraryEntry(url: URL(fileURLWithPath: "/pieces/\(title).motiff.json"), title: title, composer: composer, tags: tags,
                     modified: now.addingTimeInterval(-daysAgo * 86_400))
    }

    private var shelf: [LibraryEntry] {
        [
            entry("Für Elise", "Ludwig van Beethoven", ["Классика"], daysAgo: 0),
            entry("Ёжик в тумане", "Норштейн", ["разучиваю"], daysAgo: 2),
            entry("Вальс ля минор", "Фредерик Шопен", ["разучиваю"]),
            entry("Вальс до-диез минор", "Фредерик Шопен"),
            entry("Менуэт соль мажор", "Кристиан Петцольд", ["барокко"]),
            entry("Импровизация"),
        ]
    }

    /// The shelf and enough studies by Черни under «Э» to stand in groups (20 pieces in all).
    private var large: [LibraryEntry] {
        shelf + (1...(LibraryShelf.groupsFrom - shelf.count)).map { entry("Этюд \($0)", "Карл Черни") }
    }

    private func list(_ query: LibraryQuery, _ pieces: [LibraryEntry]? = nil) -> PolkaLibraryList {
        PolkaLibraryList.of(pieces ?? shelf, query, locale: russian, now: now, calendar: calendar)
    }

    private func titles(_ search: String) -> [String] {
        list(LibraryQuery(search: search)).groups.flatMap(\.pieces).map(\.title)
    }

    func testSearchIgnoresLetterCaseAndAccents() {
        XCTAssertEqual(titles("fur elise"), ["Für Elise"])
        XCTAssertEqual(titles("FÜR ELISE"), ["Für Elise"])
        XCTAssertEqual(titles("шопен"), ["Вальс до-диез минор", "Вальс ля минор"])
    }

    func testSearchFindsYoWithYe() {
        XCTAssertEqual(titles("ежик"), ["Ёжик в тумане"])
        XCTAssertEqual(titles("ЁЖИК"), ["Ёжик в тумане"])
    }

    func testSearchFindsEveryWordInTitleComposerOrTags() {
        XCTAssertEqual(titles("вальс ля"), ["Вальс ля минор"])
        XCTAssertEqual(titles("шопен разучиваю"), ["Вальс ля минор"])
        XCTAssertEqual(titles("вальс барокко"), [])
    }

    /// Part 11, «Поиск везде»: the titles that begin with what is typed, then a word inside, then the rest, in one sheet with no index
    /// whatever the order chosen, which puts equals in their places.
    func testWhatASearchFindsStandsByWhereItWasFound() {
        let pieces = large + [entry("Маленький вальс"), entry("Прощание", nil, ["вальс"]), entry("Анданте", "Вальсов")]
        XCTAssertEqual(list(LibraryQuery(search: "вальс"), pieces).groups.flatMap(\.pieces).map(\.title),
                       ["Вальс до-диез минор", "Вальс ля минор", "Маленький вальс", "Анданте", "Прощание"])
        for sort in [LibrarySort.composer, .recent] {
            let made = list(LibraryQuery(search: "э", sort: sort), large)
            XCTAssertEqual(made.groups.map(\.kind), [.all])
            XCTAssertEqual(made.index, [])
        }
    }

    /// Kit rules, «Группы» and «Указатель букв»: by title one sheet; at its edge the letters there are, those of the
    /// other alphabet one line.
    func testByTitleIsOneSheetWithTheLettersThereAreAtItsEdge() {
        let made = list(LibraryQuery(), large)
        XCTAssertEqual(made.groups.map(\.kind), [.all])
        let letters = made.index.map(\.letter)
        XCTAssertEqual(letters.filter { $0 != "A–Z" }, ["В", "Е", "И", "М", "Э"])
        XCTAssertEqual(letters.filter { $0 == "A–Z" }.count, 1, "Für Elise")
        XCTAssertEqual(made.index.first { $0.letter == "В" }?.first, entry("Вальс до-диез минор").url, "the first piece under it")
        XCTAssertEqual(made.index.first { $0.letter == "Э" }?.pieces, 14, "«Буква Э, 14 пьес»")
    }

    func testByComposerPutsThePiecesWithoutOneLast() {
        var query = LibraryQuery()
        query.sort = .composer
        let made = list(query, large)
        let kinds = made.groups.map(\.kind)
        XCTAssertEqual(kinds.last, .composer(nil))
        XCTAssertEqual(kinds.count, 6)
        XCTAssertTrue(kinds.contains(.composer("Фредерик Шопен")))
        // The index by composer: each surname's first letter, the list's order (by surname), so a touch on a letter lands
        // on its composer; Карл Черни is under «Ч», not «К», Ludwig van Beethoven under «A–Z»; the pieces without a
        // composer under none.
        let letters = made.index.map(\.letter)
        XCTAssertEqual(Set(letters), ["A–Z", "Н", "П", "Ч", "Ш"])
        XCTAssertEqual(letters.count, 5, "one mark per surname letter")
        let groupLetters = made.groups.compactMap { group -> String? in
            guard case .composer(let name?) = group.kind else { return nil }
            return LibraryShelf.fold(LibraryShelf.surname(name)).first.map { LibraryShelf.indexLine(String($0).uppercased(), language: "ru") }
        }
        XCTAssertEqual(letters, groupLetters, "the index in the list's order")
        XCTAssertEqual(made.index.first { $0.letter == "Ч" }?.pieces, 14, "the studies by Карл Черни")
    }

    /// Kit rules, «Группы» (L2-03): fewer than 20 pieces found stand in one list without a header, by title or composer;
    /// the order by composer still puts the pieces without one last.
    func testFewerThanTwentyPiecesStandInOneListWithoutGroups() {
        let byTitle = list(LibraryQuery())
        XCTAssertEqual(byTitle.groups.map(\.kind), [.all])
        XCTAssertEqual(byTitle.groups.first?.pieces.count, shelf.count)
        XCTAssertEqual(byTitle.index, [], "no letters at the edge of a short list")
        var query = LibraryQuery()
        query.sort = .composer
        let byComposer = list(query)
        XCTAssertEqual(byComposer.groups.map(\.kind), [.all])
        XCTAssertEqual(byComposer.groups.first?.pieces.last?.title, "Импровизация")
        XCTAssertEqual(list(LibraryQuery(search: "карнавал")).groups, [], "nothing found, no group")
        XCTAssertEqual(list(query, large).groups.count, 6, "from 20 the composers")
        XCTAssertEqual(list(query, Array(large.dropLast())).groups.map(\.kind), [.all], "19 pieces: one list")
        XCTAssertEqual(list(query, Array(large.dropLast())).index, [])
    }

    /// The letter the index marks is the one of the piece at the list's top; the pieces without a composer are under none.
    func testTheIndexMarksTheLetterOfThePieceAtTheTop() {
        let byTitle = list(LibraryQuery(), large)
        XCTAssertEqual(byTitle.indexLetter(top: entry("Вальс ля минор").url)?.letter, "В")
        XCTAssertEqual(byTitle.indexLetter(top: nil), byTitle.index.first, "before the list has scrolled")
        var query = LibraryQuery()
        query.sort = .composer
        let byComposer = list(query, large)
        XCTAssertEqual(byComposer.indexLetter(top: entry("Этюд 3").url)?.letter, "Ч")
        XCTAssertNil(byComposer.indexLetter(top: entry("Импровизация").url), "the pieces without a composer")
    }

    /// E-polka-library-4: a letter touched or stepped to is current while the list stands where it was led, near the end
    /// under an earlier letter's piece at the top too, so the next step goes on from it; scrolled on, the top decides.
    func testALetterSteppedToStaysCurrentWhereItLedTheList() throws {
        let byTitle = list(LibraryQuery(), large)
        let last = try XCTUnwrap(byTitle.index.last)
        let from = entry("Вальс ля минор").url, landed = entry("Менуэт соль мажор").url
        var stepped = PolkaLibraryList.SteppedLetter(last, top: from)
        XCTAssertTrue(stepped.stays(top: from), "the list still scrolling to it")
        XCTAssertTrue(stepped.stays(top: landed), "near the end, an earlier letter's piece at the top")
        XCTAssertNotEqual(byTitle.indexLetter(top: landed), last, "which the top alone would mark")
        XCTAssertFalse(stepped.stays(top: from), "scrolled away from it")
    }

    /// «Недавние» (canvas IN-42): the pieces opened last on this iPad by when they were, the last opened first.
    func testThePiecesOpenedLastStandByWhenTheyWereOpened() {
        let items = shelf.prefix(3).enumerated().map { at, piece in RecentItem(entry: piece, opened: now.addingTimeInterval(-Double(at * 2) * 86_400)) }
        let made = PolkaLibraryList.recent(items, now: now, calendar: calendar)
        XCTAssertEqual(made.groups.map(\.kind), [.when(.today), .when(.week)])
        XCTAssertEqual(made.groups[1].pieces.map(\.title), ["Ёжик в тумане", "Вальс ля минор"])
        XCTAssertEqual(made.found, 3)
        XCTAssertEqual(made.index, [])
    }

    /// At any count (Andrei's answer 10 of 17.12): six pieces still stand under their dates.
    func testByDateOpenedGroupsTodayThisWeekAndEarlier() {
        var query = LibraryQuery()
        query.sort = .recent
        // 1_800_000_000 is a Friday: two days before is the same week.
        let groups = list(query).groups
        XCTAssertEqual(groups.map(\.kind), [.when(.today), .when(.week), .when(.earlier)])
        XCTAssertEqual(groups[0].pieces.map(\.title), ["Für Elise"])
        XCTAssertEqual(groups[1].pieces.map(\.title), ["Ёжик в тумане"])
    }

    func testNothingFoundUnderAFilterCountsWhatTheSearchAloneFinds() {
        var query = LibraryQuery(search: "вальс")
        query.tag = "барокко"
        let found = list(query)
        XCTAssertEqual(found.found, 0)
        XCTAssertEqual(found.total, 6)
        XCTAssertEqual(found.withoutFilters, 2)
        XCTAssertNil(list(LibraryQuery(search: "карнавал")).withoutFilters)
    }

    func testTheTagsCountIgnoresLetterCase() {
        XCTAssertEqual(PolkaLibraryList.tagged("Разучиваю", in: shelf), 2)
    }

    /// docs/performance.md: results within 100 ms of each key in a library of 200+ pieces; the list is made off the main
    /// thread, and here, with the simulator's slack, it is held to a tenth of that per key.
    func testTwoHundredAndOnePiecesAreListedWellWithinAKey() {
        let library = (0..<201).map { index in
            entry("Пьеса \(index) Étude", index % 3 == 0 ? nil : "Композитор \(index % 17)", ["тег \(index % 7)"], daysAgo: Double(index))
        }
        let keys = ["e", "et", "etu", "etud", "etude 1"]
        let start = Date()
        for key in keys {
            _ = PolkaLibraryList.of(library, LibraryQuery(search: key), locale: russian, now: now, calendar: calendar)
        }
        let perKey = Date().timeIntervalSince(start) / Double(keys.count)
        XCTAssertLessThan(perKey, 0.1)
        let found = PolkaLibraryList.of(library, LibraryQuery(search: "ÉTUDE 1"), locale: russian, now: now, calendar: calendar)
        XCTAssertEqual(found.total, 201)
        XCTAssertGreaterThan(found.found, 0)
        XCTAssertLessThan(found.found, 201)
    }
}
