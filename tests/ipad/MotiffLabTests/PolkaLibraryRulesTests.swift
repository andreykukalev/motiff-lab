import XCTest
@testable import MotiffLab

/// The rules of the library of «Полка» the lines and dialogs follow: the words searched for marked whatever their letter
/// case and accents, and where they were found («Найдено по названию», B-59); a piece's card as music-core answers it and
/// where the musician stopped in words (B-12, B-58); saved selections by name (brief 6.8.2 item 7); the tags of several
/// pieces put on, renamed (merged) and taken off (items 4, 8).
final class PolkaLibraryRulesTests: XCTestCase {
    private let russian = UIText.of("ru")

    private func entry(_ title: String, _ composer: String? = nil, _ tags: [String] = [], playlists: [String] = []) -> LibraryEntry {
        var made = LibraryEntry(url: URL(fileURLWithPath: "/pieces/\(title).motiff.json"), project: title, title: title,
                                composer: composer, tags: tags, playlists: playlists, modified: Date(timeIntervalSince1970: 0))
        made.sources = [.notes]
        return made
    }

    private func marked(_ text: String, _ search: String) -> [String] {
        PolkaLibraryList.marks(in: text, PolkaLibraryList.words(search)).map { String(text[$0]) }
    }

    // MARK: - Search marks and where it found

    func testMarksTheWordsSearchedWhateverTheirCaseAndAccents() {
        XCTAssertEqual(marked("Ёжик в тумане", "ежик"), ["Ёжик"])
        XCTAssertEqual(marked("Für Elise", "FUR"), ["Für"])
        XCTAssertEqual(marked("Вальс ля минор", "вальс минор"), ["Вальс", "минор"])
        XCTAssertEqual(marked("Вальс, вальс", "вальс"), ["Вальс", "вальс"])
        XCTAssertEqual(marked("Вальс ля минор", ""), [])
    }

    func testSaysWhereTheSearchFoundThePieces() {
        let shelf = [entry("Вальс ля минор", "Фредерик Шопен", ["разучиваю"]), entry("Менуэт", "Петцольд", ["барокко"], playlists: ["Концерт"])]
        func found(_ search: String) -> [PolkaLibraryList.Field] {
            PolkaLibraryList.of(shelf, LibraryQuery(search: search), locale: Locale(identifier: "ru"), now: Date(), calendar: .current).matchedBy
        }
        XCTAssertEqual(found("шопен"), [.composer])
        XCTAssertEqual(found("вальс разучиваю"), [.title, .tags])
        XCTAssertEqual(found("концерт"), [.playlists])
        XCTAssertEqual(found(""), [])
    }

    func testTheFoundLineNamesTheFieldsAndTheFilters() {
        let shelf = [entry("Вальс ля минор", "Фредерик Шопен"), entry("Вальс до-диез минор", "Фредерик Шопен"), entry("Менуэт")]
        var query = LibraryQuery(search: "вальс")
        query.composer = "Фредерик Шопен"
        let list = PolkaLibraryList.of(shelf, query, locale: Locale(identifier: "ru"), now: Date(), calendar: .current)
        XCTAssertEqual(PolkaLibraryFoundWords.line(list, query, russian), "2 из 3. Найдено по названию, композитор Фредерик Шопен.")
        let filtered = LibraryQuery(composer: "Фредерик Шопен")
        let alone = PolkaLibraryList.of(shelf, filtered, locale: Locale(identifier: "ru"), now: Date(), calendar: .current)
        XCTAssertEqual(PolkaLibraryFoundWords.line(alone, filtered, russian), "2 из 3.")
    }

    // MARK: - A piece's card and where it stopped

    private let answer = """
    {"card": {"key": {"name": "ля минор", "inferred": true}, "meter": "3/8", "tempo": 72, "tempoInferred": false,
    "stopped": {"firstBar": 1, "lastBar": 8, "start": false, "tempoPercent": 70, "loop": true, "hands": "left"}}}
    """

    func testReadsTheCardMusicCoreAnswers() throws {
        let card = try XCTUnwrap(PolkaPieceCard(answer: answer))
        XCTAssertEqual(card.key, "ля минор")
        XCTAssertTrue(card.keyInferred)
        XCTAssertEqual(card.meter, "3/8")
        XCTAssertEqual(card.tempo, 72)
        XCTAssertEqual(card.stopped, PolkaPieceCard.Stopped(firstBar: 1, lastBar: 8, start: false, tempoPercent: 70, loop: true, hands: "left"))
        XCTAssertNil(PolkaPieceCard(answer: #"{"error": "badRequest", "message": "no"}"#))
        let bare = try XCTUnwrap(PolkaPieceCard(answer: #"{"card": {"key": null, "meter": null, "tempo": null, "stopped": null}}"#))
        XCTAssertNil(bare.key)
        XCTAssertNil(PolkaLibraryFactsWords.line(bare))
    }

    func testSaysWhereTheMusicianStoppedAndHowItWasPlayed() throws {
        let piece = entry("Вальс")
        var card = try XCTUnwrap(PolkaPieceCard(answer: answer))
        XCTAssertEqual(PolkaLibraryFactsWords.line(card), "ля минор · 3/8")
        XCTAssertEqual(PolkaLibraryFactsWords.stopped(card, entry: piece, text: russian), "такты 1–8")
        XCTAssertTrue(PolkaLibraryFactsWords.knowsStop(card, entry: piece))
        XCTAssertEqual(PolkaLibraryFactsWords.played(card.stopped, text: russian), ["70 %", "повтор", "левая рука"])
        XCTAssertEqual(PolkaLibraryFactsWords.spokenKey(entry: piece, card: card, text: russian),
                       "ля минор · 3/8, тональность определена по нотам")
        card.stopped = PolkaPieceCard.Stopped(firstBar: 33, lastBar: 33, start: false)
        XCTAssertEqual(PolkaLibraryFactsWords.stopped(card, entry: piece, text: russian), "такт 33")
        XCTAssertEqual(PolkaLibraryFactsWords.played(card.stopped, text: russian), [])
        card.stopped = PolkaPieceCard.Stopped(firstBar: 1, lastBar: 1, start: true)
        XCTAssertEqual(PolkaLibraryFactsWords.stopped(card, entry: piece, text: russian), "начало")
        card.stopped = nil
        XCTAssertEqual(PolkaLibraryFactsWords.stopped(card, entry: piece, text: russian), "—")
        XCTAssertEqual(PolkaLibraryFactsWords.stopped(nil, entry: piece, text: russian), "—")
        XCTAssertFalse(PolkaLibraryFactsWords.knowsStop(nil, entry: piece), "«Продолжить» says nothing of a place not known")
    }

    func testAPdfAloneSaysThePageItWasLeftOn() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaLibraryRulesTests"))
        defaults.removePersistentDomain(forName: "PolkaLibraryRulesTests")
        var pdf = entry("Скан")
        pdf.withoutNotes = true
        pdf.sources = [.pdf]
        XCTAssertEqual(PolkaLibraryFactsWords.stopped(nil, entry: pdf, text: russian, defaults: defaults), "—")
        defaults.set(3, forKey: ViewStates.pdfPageKey("Скан"))
        XCTAssertEqual(PolkaLibraryFactsWords.stopped(nil, entry: pdf, text: russian, defaults: defaults), "страница 3")
        XCTAssertEqual(PolkaLibraryFactsWords.spokenKey(entry: pdf, card: nil, text: russian), "нот пока нет")
    }

    // MARK: - Saved selections

    func testASelectionKeepsTheSearchAndFiltersByName() {
        var query = LibraryQuery(search: " бах ", sort: .composer)
        query.tag = "учу"
        let saved = PolkaLibrarySelections.saving("Бах, учу", query, in: [])
        XCTAssertEqual(saved.map(\.name), ["Бах, учу"])
        XCTAssertEqual(saved.first?.query(sort: .title), LibraryQuery(search: "бах", tag: "учу"))
        XCTAssertTrue(saved.first?.lists(LibraryQuery(search: "бах", sort: .recent, tag: "учу")) ?? false)
        XCTAssertFalse(saved.first?.lists(LibraryQuery(search: "бах")) ?? true)
    }

    func testASelectionOfTheSameNameIsReplacedAndAnEmptyOneIsNotSaved() {
        let first = PolkaLibrarySelections.saving("Шопен", LibraryQuery(search: "шопен"), in: [])
        let both = PolkaLibrarySelections.saving("Вальсы", LibraryQuery(search: "вальс"), in: first)
        let replaced = PolkaLibrarySelections.saving("шопен", LibraryQuery(composer: "Фредерик Шопен"), in: both)
        XCTAssertEqual(replaced.map(\.name), ["шопен", "Вальсы"])
        XCTAssertEqual(replaced.first?.composer, "Фредерик Шопен")
        XCTAssertEqual(PolkaLibrarySelections.saving("Всё", LibraryQuery(), in: both), both)
        XCTAssertEqual(PolkaLibrarySelections.saving("  ", LibraryQuery(search: "бах"), in: both), both)
    }

    func testSelectionsAreKeptOnTheDevice() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaLibrarySelections"))
        defaults.removePersistentDomain(forName: "PolkaLibrarySelections")
        let saved = PolkaLibrarySelections.saving("Бах", LibraryQuery(search: "бах"), in: [])
        PolkaLibrarySelections.write(saved, defaults)
        XCTAssertEqual(PolkaLibrarySelections.read(defaults), saved)
    }

    // MARK: - Tags of several pieces

    func testTagsPutOnSeveralPiecesKeepEachPiecesOwn() {
        let edit = PolkaLibraryTagEdit.add(["учу", "Барокко"])
        XCTAssertEqual(edit.applied(to: ["Учу"], library: ["барокко"]), ["Учу", "барокко"])
        XCTAssertEqual(edit.applied(to: [], library: []), ["учу", "Барокко"])
    }

    func testARenameToAnotherTagsNameMergesThem() {
        XCTAssertEqual(PolkaLibraryTagEdit.rename("учу", to: "Разучиваю").applied(to: ["учу", "Шопен"], library: ["учу"]),
                       ["Разучиваю", "Шопен"])
        XCTAssertEqual(PolkaLibraryTagEdit.rename("учу", to: "разучиваю").applied(to: ["Учу", "Разучиваю"], library: ["учу", "Разучиваю"]),
                       ["Разучиваю"])
        XCTAssertEqual(PolkaLibraryTagEdit.rename("учу", to: "  ").applied(to: ["учу"], library: []), ["учу"])
        XCTAssertEqual(PolkaLibraryTagEdit.rename("учу", to: "барокко").applied(to: ["Шопен"], library: []), ["Шопен"])
    }

    func testARemovedTagComesOffEveryPieceWhateverItsCase() {
        XCTAssertEqual(PolkaLibraryTagEdit.remove("учу").applied(to: ["Учу", "Шопен"], library: []), ["Шопен"])
        let shelf = [entry("Вальс", nil, ["Учу"]), entry("Менуэт", nil, ["барокко"])]
        XCTAssertEqual(PolkaLibraryTagEdit.pieces(with: "учу", in: shelf), [shelf[0].url])
    }
}
