import XCTest
@testable import MotiffLab

/// The rules of the library of «Полка» the lines and dialogs follow: the words searched for marked whatever their letter
/// case and accents, and where they were found («Найдено по названию», B-59); a piece's card as music-core answers it, its
/// words (kit rules, «Библиотека: карточка пьесы»: «≈» for an assumed key, the materials' words, «Ваше место»); saved
/// selections by name (brief 6.8.2 item 7); the tags of several pieces put on, renamed (merged) and taken off (items 4, 8).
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
    "stopped": {"address": "4.3–8", "addressSpoken": "с такта 4, доли 3, по такт 8", "start": false, "tempoPercent": 70, "loop": true, "hands": "left"}}}
    """

    private let place = SaidWords(shown: "4.3–8", spoken: "с такта 4, доли 3, по такт 8")

    func testReadsTheCardMusicCoreAnswers() throws {
        let card = try XCTUnwrap(PolkaPieceCard(answer: answer))
        XCTAssertEqual(card.key, "ля минор")
        XCTAssertTrue(card.keyInferred)
        XCTAssertEqual(card.meter, "3/8")
        XCTAssertEqual(card.tempo, 72)
        XCTAssertEqual(card.stopped, PolkaPieceCard.Stopped(address: place, start: false, tempoPercent: 70, loop: true, hands: "left"))
        XCTAssertNil(PolkaPieceCard(answer: #"{"error": "badRequest", "message": "no"}"#))
        let bare = try XCTUnwrap(PolkaPieceCard(answer: #"{"card": {"key": null, "meter": null, "tempo": null, "stopped": null}}"#))
        XCTAssertNil(bare.key)
        XCTAssertNil(PolkaLibraryFactsWords.line(bare))
    }

    func testSaysWhereThePieceOpensAndHowItWasPlayed() throws {
        let piece = entry("Вальс")
        var card = try XCTUnwrap(PolkaPieceCard(answer: answer))
        XCTAssertEqual(PolkaLibraryFactsWords.place(card, entry: piece, text: russian), .bars(place))
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(.bars(place), text: russian), "4.3–8", "numerals on the card (kit, «Такты числами»)")
        XCTAssertEqual(PolkaLibraryFactsWords.played(card.stopped, text: russian), ["70 %", "повтор", "левая рука"])
        let bar = SaidWords(shown: "33.", spoken: "такт 33")
        card.stopped = PolkaPieceCard.Stopped(address: bar, start: false)
        XCTAssertEqual(PolkaLibraryFactsWords.place(card, entry: piece, text: russian), .bars(bar))
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(.bars(bar), text: russian), "33.")
        XCTAssertEqual(PolkaLibraryFactsWords.played(card.stopped, text: russian), [])
        card.stopped = PolkaPieceCard.Stopped(address: SaidWords(shown: "1.", spoken: "такт 1"), start: true)
        XCTAssertEqual(PolkaLibraryFactsWords.place(card, entry: piece, text: russian), .at("начало"))
        card.stopped = nil
        XCTAssertEqual(PolkaLibraryFactsWords.place(card, entry: piece, text: russian), .notOpened, "a card without a resume point")
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(.notOpened, text: russian), "ещё не открывали")
        XCTAssertEqual(PolkaLibraryFactsWords.place(nil, entry: piece, text: russian), .unknown, "its card not read yet")
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(.unknown, text: russian), "—")
        XCTAssertEqual(PolkaLibraryPlaceLine.spoken(.bars(bar), text: russian), "Ваше место: такт 33", "VoiceOver keeps the word")
        XCTAssertEqual(PolkaLibraryPlaceLine.spoken(.notOpened, text: russian), "ещё не открывали")
    }

    /// Kit rules, «Порядок строк» 2: the key the app assumed is written «≈ ля минор», VoiceOver says «предположительно».
    func testAnAssumedKeyIsMarkedInWordsAndSaid() throws {
        let piece = entry("Вальс")
        var card = try XCTUnwrap(PolkaPieceCard(answer: answer))
        XCTAssertEqual(PolkaLibraryFactsWords.line(card), "≈ ля минор · 3/8")
        XCTAssertEqual(PolkaLibraryFactsWords.spokenKey(entry: piece, card: card, text: russian), "предположительно ля минор · 3/8")
        card.keyInferred = false
        XCTAssertEqual(PolkaLibraryFactsWords.line(card), "ля минор · 3/8")
        XCTAssertEqual(PolkaLibraryFactsWords.spokenKey(entry: piece, card: card, text: russian), "ля минор · 3/8")
    }

    /// Andrei's answer 7 of 21.12: the key, metre and tempo left the piece screen's top line for «Сведения о пьесе».
    func testTheDetailsSayTheKeyMetreAndTempoAsTheCardDoes() throws {
        var card = try XCTUnwrap(PolkaPieceCard(answer: answer))
        XCTAssertEqual(PolkaLibraryFactsWords.music(card, text: russian), "≈ ля минор · 3/8 · ♩ = 72")
        XCTAssertEqual(PolkaLibraryFactsWords.music(card, spoken: true, text: russian), "предположительно ля минор · 3/8 · ♩ = 72")
        card.keyInferred = false
        card.tempo = nil
        XCTAssertEqual(PolkaLibraryFactsWords.music(card, text: russian), "ля минор · 3/8")
        XCTAssertNil(PolkaLibraryFactsWords.music(nil, text: russian), "its card not read yet")
        let bare = try XCTUnwrap(PolkaPieceCard(answer: #"{"card": {"key": null, "meter": null, "tempo": null, "stopped": null}}"#))
        XCTAssertNil(PolkaLibraryFactsWords.music(bare, text: russian))
    }

    /// E-polka-library-1, Andrei's answer 4 of 18.12: a piece that is only its recording says where the musician stopped
    /// in it, as this iPad keeps it («3:12 записи», kit), or that it was never opened; no place is made up; its key line
    /// says it has no notes.
    func testARecordingAloneSaysWhereTheMusicianStoppedInIt() throws {
        let suite = "PolkaLibraryRulesTests.recording"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        var recording = entry("Этюд на слух")
        recording.sources = [.recording]
        recording.recording = "src_rec"
        XCTAssertEqual(PolkaLibraryFactsWords.place(nil, entry: recording, text: russian, defaults: defaults), .notOpened)
        ViewStates.keepRecordingPlace(192_400, "Этюд на слух", "src_rec", in: defaults)
        XCTAssertEqual(PolkaLibraryFactsWords.place(nil, entry: recording, text: russian, defaults: defaults), .at("3:12 записи"))
        ViewStates.keepRecordingPlace(0, "Этюд на слух", "src_rec", in: defaults)
        XCTAssertEqual(PolkaLibraryFactsWords.place(nil, entry: recording, text: russian, defaults: defaults), .at("начало"),
                       "opened and left at its start")
        XCTAssertEqual(PolkaLibraryFactsWords.spokenKey(entry: recording, card: nil, text: russian), "нот пока нет")
    }

    /// Andrei's answer 7 of 17.12: «Ноты распознаны» only for notes from a scan or photos, «Ноты из записи» for notes from a
    /// recording, each in place of «Ноты»; «Фото страниц» and «MIDI» stay; the guitar's draft is not listed.
    func testTheCardNamesTheNotesByWhereTheyCameFrom() {
        XCTAssertEqual(LibrarySource.onCard([.notes, .marks]), [.notes, .marks])
        XCTAssertEqual(LibrarySource.onCard([.pdf, .notes, .scanned]), [.pdf, .scanned])
        XCTAssertEqual(LibrarySource.onCard([.notes, .heard, .guitar]), [.heard])
        XCTAssertEqual(LibrarySource.cardWords([.pdf, .notes, .scanned, .recording], russian), "PDF, Ноты распознаны, Запись")
        XCTAssertEqual(LibrarySource.cardWords([.notes, .heard], russian), "Ноты из записи")
        XCTAssertEqual(LibrarySource.cardWords([.notes, .photos, .midi], russian), "Ноты, Фото страниц, MIDI")
    }

    func testAPdfAloneSaysThePageItWasLeftOn() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaLibraryRulesTests"))
        defaults.removePersistentDomain(forName: "PolkaLibraryRulesTests")
        var pdf = entry("Скан")
        pdf.withoutNotes = true
        pdf.sources = [.pdf]
        XCTAssertEqual(PolkaLibraryFactsWords.place(nil, entry: pdf, text: russian, defaults: defaults), .notOpened)
        defaults.set(3, forKey: ViewStates.pdfPageKey("Скан"))
        XCTAssertEqual(PolkaLibraryFactsWords.place(nil, entry: pdf, text: russian, defaults: defaults), .at("страница 3"))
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

    /// Kit rules, «Вид «Подробно / Кратко»»: the look chosen is kept on the iPad and comes back with the next library.
    @MainActor
    func testTheCardsLookIsKeptOnTheDevice() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaLibraryLook"))
        defaults.removePersistentDomain(forName: "PolkaLibraryLook")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let library = LibraryModel(language: "ru", folder: { folder }, defaults: defaults)
        let browser = PolkaLibraryBrowser(library: library, defaults: defaults)
        XCTAssertEqual(browser.look, .detailed, "whole cards at first")
        browser.look = .brief
        XCTAssertEqual(defaults.string(forKey: PolkaLibraryBrowser.lookKey), "brief")
        XCTAssertEqual(PolkaLibraryBrowser(library: library, defaults: defaults).look, .brief)
    }

    /// S5 of the 1.22 screen check: the title of a saved selection, as of a tag (B-60), counts the pieces it finds, as the
    /// column does, not the library's, and none while nothing is found (B-143). What is found is told on its line, unless
    /// the title says it all or there is nothing to tell (B-59, E-polka-library-7).
    @MainActor
    func testTheTitleCountsWhatItNames() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaLibrarySelectionCount"))
        defaults.removePersistentDomain(forName: "PolkaLibrarySelectionCount")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = LibraryModel(language: "en", folder: { folder }, defaults: defaults)
        for (id, tag) in [("petzold-minuet-g", "Dance"), ("bach-prelude-c", "Classical")] {
            let starter = try XCTUnwrap(StarterPieces.all.first { $0.id == id }, "\(id) is in the app")
            await library.openStarter(starter, tag: tag)
            let piece = try XCTUnwrap(library.piece, library.failure.map { "\($0)" } ?? "not opened")
            library.piece = nil
            _ = await MusicCore.run { MusicCore.close(piece: piece.id) }
        }
        let browser = PolkaLibraryBrowser(library: library, defaults: defaults)
        browser.section = .pieces
        func ask(_ query: LibraryQuery, finds: Int) async throws {
            library.query = query
            for _ in 0..<100 where browser.list.found != finds || browser.list.total != 2 {
                try await Task.sleep(for: .milliseconds(20))
            }
            XCTAssertEqual(browser.list.found, finds)
        }
        try await ask(LibraryQuery(search: "minuet"), finds: 1)
        XCTAssertEqual(browser.shownCount, 2, "a search of all the pieces")
        XCTAssertTrue(browser.tellsFound)
        browser.saveSelection("Minuet")
        XCTAssertEqual(browser.shownSelection?.name, "Minuet")
        XCTAssertEqual(browser.shownCount, 1, "the selection's one piece, not the library's two")
        XCTAssertTrue(browser.tellsFound, "a selection's search is cleared from its line")
        try await ask(LibraryQuery(search: "sonata"), finds: 0)
        XCTAssertNil(browser.shownCount)
        XCTAssertFalse(browser.tellsFound)
        try await ask(LibraryQuery(tag: "Dance"), finds: 1)
        XCTAssertEqual(browser.shownCount, 1, "the tag's one piece")
        XCTAssertFalse(browser.tellsFound, "the title names the tag and counts its pieces")
        try await ask(LibraryQuery(), finds: 2)
        XCTAssertNil(browser.shownSelection)
        XCTAssertEqual(browser.shownCount, 2, "all the pieces")
        XCTAssertFalse(browser.tellsFound)
    }

    // MARK: - Tags of several pieces

    /// A card's «⋯» says «плейлист» only where its menu offers it, while the playlists can change (kit rules, «Справа»).
    @MainActor func testTheCardsMoreNamesThePlaylistOnlyWhereItIsOffered() {
        let row = { (key: String) in PolkaAction(title: self.russian[key]) {} }
        let all = [row("polkaLibrary.details"), row("polkaLibrary.choose.playlist"), row("polkaLibrary.choose.tag"), row("polkaLibrary.delete.ask")]
        XCTAssertEqual(PolkaLibraryMoreButton.name("Менуэт", actions: all, text: russian), "«Менуэт»: сведения, плейлист, тег, удалить")
        let locked = all.filter { $0.title != russian["polkaLibrary.choose.playlist"] }
        XCTAssertEqual(PolkaLibraryMoreButton.name("Менуэт", actions: locked, text: russian), "«Менуэт»: сведения, тег, удалить")
    }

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

    /// «Поставить тег» says why it waits while no tag is picked or typed (S7 of the 1.22 screen check; kit rules,
    /// «Недоступное»), pointing to the library's tags offered under the field when there are any.
    @MainActor
    func testPuttingATagSaysWhyItWaits() {
        XCTAssertEqual(PolkaLibraryTagPiecesDialog.cannotPut([], library: ["Классика"], text: russian),
                       russian["polkaLibrary.choose.tag.pickOne"])
        XCTAssertEqual(PolkaLibraryTagPiecesDialog.cannotPut([], library: [], text: russian), russian["polkaLibrary.choose.tag.typeOne"])
        XCTAssertNil(PolkaLibraryTagPiecesDialog.cannotPut(["Классика"], library: ["Классика"], text: russian))
    }

    /// Kit, «Весь холст в виде «Лист на пюпитре»»: a notice is two to four words, and what explains them is in its (i).
    @MainActor
    func testALibraryNoticeIsTwoToFourWordsWithTheRestInItsInfo() {
        let whats: [PolkaLibraryNotice.What] = [.tags, .playlists, .notDeleted("Вальс"), .noNotes("Вальс"), .pdfAway("Вальс", .elsewhere), .pdfAway("Вальс", .offline), .notPicked,
                                                .notOpened(.locked), .notOpened(.unread(nil))]
        for text in [russian, UIText.of("en")] {
            for what in whats {
                let notice = PolkaLibraryNotice(what, text)
                XCTAssertTrue((2...4).contains(notice.text.split(separator: " ").count), notice.text)
                XCTAssertFalse(notice.text.hasSuffix("."), notice.text)
                XCTAssertNotNil(notice.detail, notice.text)
            }
        }
        // No promise («пока») in what is missing (brief 7.1 rule 19).
        XCTAssertEqual(PolkaLibraryNotice(.noNotes("Вальс"), russian).text, "Нот нет")
        XCTAssertEqual(PolkaLibraryNotice(.noNotes("Вальс"), russian).detail, "У пьесы «Вальс» нет ни нот, ни PDF, ни записи.")
        XCTAssertEqual(PolkaLibraryNotice(.noNotes("Waltz"), UIText.of("en")).detail, "“Waltz” has no notes, no PDF and no recording.")
        XCTAssertEqual(PolkaLibraryNotice(.notDeleted("Вальс"), russian).detail,
                       "Пьеса «Вальс» осталась в библиотеке. Попробуйте ещё раз.")
        XCTAssertEqual(PolkaLibraryNotice(.notOpened(.locked), russian).detail,
                       "Защищён паролем. Откройте его в приложении, где покупали, и сохраните копию без пароля.")
    }
}
