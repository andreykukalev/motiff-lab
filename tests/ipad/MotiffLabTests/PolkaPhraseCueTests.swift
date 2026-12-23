import XCTest

@testable import MotiffLab

/// The musician's phrases on the piece screen (kit rules, «Знак своей фразы» and «Части фразы»; canvas F-01…F-13;
/// brief 4.3.9, 4.3.14, 4.3.19): how a phrase or a part is named (PhrasePlace), what the open strip offers about them
/// (PolkaPhraseCue), what «Разделить здесь» says it makes, what the page is given to draw (PhraseSignsModel), the
/// rows of «Фразы» and two of them side by side (PolkaPhraseMap, PolkaPlacesCompare), and the pencil's first-open line.
@MainActor
final class PolkaPhraseCueTests: XCTestCase {
    private let russian = UIText(language: "ru")
    private let bar = 1920

    /// Bars of four quarters from bar 1, one beat told for each quarter.
    private var beats: BarBeats {
        BarBeats(marks: (1...12).flatMap { bar in
            (1...4).map { BarBeats.Mark(at: Double((bar - 1) * 1920 + ($0 - 1) * 480), place: BarBeat(bar: bar, beat: $0)) }
        })
    }

    /// Phrases 1 (bars 1–4, «тема»), 2 (bars 5–8, parts а 5–6 and б 7–8) and 3 (bars 9–10); bars 11–12 unmarked.
    /// `remembered` is the phrase stopped at, with its part.
    private func phrases(remembered: (phrase: Int, part: Int?)? = nil, letters: String = "абв") throws -> PiecePhrases {
        func span(_ first: Int, _ last: Int) -> String {
            #""onset": \#((first - 1) * bar), "end": \#(last * bar), "selectable": {"onset": \#((first - 1) * bar), "end": \#(last * bar)}"#
        }
        func phrase(_ number: Int, _ name: String, _ first: Int, _ last: Int, parts: String = "") -> String {
            #"{"number": \#(number), "name": \#(name), \#(span(first, last)), "firstBar": \#(first), "lastBar": \#(last), "bar": \#(first), "beat": 1, "parts": [\#(parts)], "splitLetters": [\#(letters.prefix(parts.isEmpty ? 2 : 3).map { #""\#($0)""# }.joined(separator: ", "))]}"#
        }
        let parts = #"{"index": 0, "letter": "а", "name": null, \#(span(5, 6))}, {"index": 1, "letter": "б", "name": null, \#(span(7, 8))}"#
        let stopped = remembered.map { #"{"onset": 0, "end": 1, "phrase": \#($0.phrase), "part": \#($0.part.map(String.init) ?? "null")}"# } ?? "null"
        let state = #"{"ends": [7680, 15360, 19200], "cuts": [11520], "names": [{"at": 0, "name": "тема"}], "partNames": [], "remembered": null}"#
        let answer = #"{"phrases": [\#(phrase(1, #""тема""#, 1, 4)), \#(phrase(2, "null", 5, 8, parts: parts)), \#(phrase(3, "null", 9, 10))], "#
            + #""remembered": \#(stopped), "state": \#(state), "sections": []}"#
        return try XCTUnwrap(PiecePhrases(answer: answer))
    }

    private func tick(bar number: Int, beat: Int = 1) -> Double {
        Double((number - 1) * bar + (beat - 1) * 480)
    }

    private func cue(_ phrases: PiecePhrases, place: Range<Double>? = nil, cursor: Double, opening: PolkaStripOpening? = .touched,
                     jumped: Double? = nil) -> PolkaPhraseCue? {
        PolkaPhraseCue.of(phrases: phrases, place: place, cursor: cursor, opening: opening, jumped: jumped, beats: beats)
    }

    // MARK: - Names

    /// The shelf names the place by the phrase or part it is, a named one by its name alone (kit rev 53, canvas
    /// PS-02); the strip writes it by hand; VoiceOver says its number, its name and its bars.
    func testAPhraseAndAPartAreNamedOnTheShelfInTheStripAndForVoiceOver() throws {
        let phrases = try phrases()
        let theme = try XCTUnwrap(phrases.place(selected: 0..<7680))
        XCTAssertEqual(theme.title(russian), "тема")
        XCTAssertEqual(theme.hand(russian), "тема")
        XCTAssertEqual(theme.spoken(in: beats, russian), "Фраза 1, тема, такты 1–4")
        let second = try XCTUnwrap(phrases.place(phrase: 2, part: nil))
        XCTAssertEqual(second.title(russian), "Фраза 2")
        XCTAssertEqual(second.hand(russian), "фраза 2")
        XCTAssertEqual(second.spoken(in: beats, russian), "Фраза 2, такты 5–8")
        let part = try XCTUnwrap(phrases.place(selected: 11520..<15360))
        XCTAssertEqual(part.number, "2б")
        XCTAssertEqual(part.title(russian), "Часть 2б")
        XCTAssertEqual(part.hand(russian), "часть 2б")
        XCTAssertEqual(part.spoken(in: beats, russian), "Часть 2б, такты 7–8")
        XCTAssertEqual(UIText(language: "en").format("polkaPiece.choosePart", "2b"), "Choose part 2b")
    }

    /// A place is an own phrase or part only exactly; a phrase first, where a part would be the same span.
    func testOnlyAnExactPlaceIsAPhraseOrAPart() throws {
        let phrases = try phrases()
        XCTAssertNil(phrases.place(selected: 0..<5760), "inside a phrase")
        XCTAssertNil(phrases.place(selected: nil))
        let whole = try XCTUnwrap(phrases.place(selected: 7680..<15360))
        XCTAssertNil(whole.part, "the phrase whole")
        XCTAssertEqual(phrases.place(at: tick(bar: 7))?.number, "2б", "the part that holds a tick")
        XCTAssertEqual(phrases.place(at: tick(bar: 2))?.number, "1")
        XCTAssertNil(phrases.place(at: tick(bar: 11)), "nothing is marked after the last phrase")
        XCTAssertNil(phrases.place(phrase: 2, part: 5))
    }

    // MARK: - What the open strip offers

    /// The piece opened with a phrase stopped at: «Продолжить с фразы N»; with none, the strip offers as at any time.
    func testAnOpenedPieceGoesOnFromThePhraseStoppedAt() throws {
        let stopped = try phrases(remembered: (2, 1))
        let part = try XCTUnwrap(stopped.place(phrase: 2, part: 1))
        XCTAssertEqual(cue(stopped, cursor: 0, opening: .held(.opening)), .resume(part))
        XCTAssertEqual(stopped.rememberedPlace?.number, "2б")
        let none = try phrases()
        let first = try XCTUnwrap(none.place(phrase: 1, part: nil))
        XCTAssertEqual(cue(none, cursor: 0, opening: .held(.opening)), .choose(first))
    }

    /// After a jump from the strip that left the cursor out of sight: the phrase the notes went to, unless it is the place.
    func testAfterAJumpThePhraseJumpedToIsOffered() throws {
        let phrases = try phrases()
        let third = try XCTUnwrap(phrases.place(phrase: 3, part: nil))
        XCTAssertEqual(cue(phrases, cursor: 0, opening: .held(.away), jumped: tick(bar: 9)), .choose(third))
        XCTAssertNil(cue(phrases, place: third.span, cursor: 0, opening: .held(.away), jumped: tick(bar: 9)))
    }

    /// E-phrase-cue-1: the cursor in a phrase that is not the place offers that phrase; where nothing is marked, nothing.
    func testTheCursorInAnotherPhraseOffersIt() throws {
        let phrases = try phrases()
        let first = try XCTUnwrap(phrases.place(phrase: 1, part: nil))
        XCTAssertEqual(cue(phrases, cursor: tick(bar: 2)), .choose(first))
        XCTAssertEqual(cue(phrases, place: 15360..<19200, cursor: tick(bar: 2)), .choose(first))
        XCTAssertEqual(cue(phrases, place: 0..<1920, cursor: tick(bar: 2)), .choose(first), "a place inside it is not it")
        XCTAssertNil(cue(phrases, cursor: tick(bar: 11)))
        XCTAssertNil(PolkaPhraseCue.of(phrases: nil, place: nil, cursor: 0, opening: .touched, jumped: nil, beats: beats))
    }

    /// E-phrase-cue-2: the cursor inside the chosen phrase offers a part's boundary there, in a part's first bar that
    /// part; a chosen part offers nothing.
    func testInsideTheChosenPhraseItIsDividedOrItsPartChosen() throws {
        let phrases = try phrases()
        let first = try XCTUnwrap(phrases.place(phrase: 1, part: nil))
        XCTAssertNil(cue(phrases, place: first.span, cursor: 0), "at its start there is nothing to divide")
        XCTAssertEqual(cue(phrases, place: first.span, cursor: tick(bar: 3)), .split(first, at: tick(bar: 3)))
        let second = try XCTUnwrap(phrases.place(phrase: 2, part: nil))
        let partA = try XCTUnwrap(phrases.place(phrase: 2, part: 0))
        let partB = try XCTUnwrap(phrases.place(phrase: 2, part: 1))
        XCTAssertEqual(cue(phrases, place: second.span, cursor: tick(bar: 5)), .choose(partA))
        XCTAssertEqual(cue(phrases, place: second.span, cursor: tick(bar: 7, beat: 3)), .choose(partB))
        XCTAssertEqual(cue(phrases, place: second.span, cursor: tick(bar: 6)), .split(second, at: tick(bar: 6)))
        XCTAssertNil(cue(phrases, place: 11520..<15360, cursor: tick(bar: 8)), "the place is a part")
    }

    /// «Разделить здесь» says what it makes: the two parts by their letters and bars; in a divided phrase the part
    /// with the cursor is divided.
    func testSplitSaysTheTwoPartsItMakes() throws {
        let phrases = try phrases()
        let first = try XCTUnwrap(phrases.place(phrase: 1, part: nil))
        XCTAssertEqual(PolkaPhraseCue.splitWords(first, at: tick(bar: 3), beats: beats, text: russian), "станет 1а 1–2 и 1б 3–4")
        XCTAssertEqual(PolkaPhraseCue.splitWords(first, at: tick(bar: 4), beats: beats, text: russian, spoken: true), "станет 1а такты 1–3 и 1б такт 4", "VoiceOver")
        XCTAssertEqual(PolkaPhraseCue.splitWords(first, at: tick(bar: 4), beats: beats, text: russian), "станет 1а 1–3 и 1б 4.", "one bar by its number with a point (Andrei, 22.12)")
        let latin = try XCTUnwrap(self.phrases(letters: "abc").place(phrase: 1, part: nil), "the letters are music-core's, in the piece's language")
        XCTAssertEqual(PolkaPhraseCue.splitWords(latin, at: tick(bar: 3), beats: beats, text: UIText(language: "en")), "becomes 1a 1–2 and 1b 3–4")
        let second = try XCTUnwrap(phrases.place(phrase: 2, part: nil))
        XCTAssertEqual(PolkaPhraseCue.splitWords(second, at: tick(bar: 8), beats: beats, text: russian), "станет 2б 7. и 2в 8.")
        XCTAssertEqual(PolkaPhraseCue.splitWords(first, at: tick(bar: 3) + 960, beats: beats, text: russian), "станет 1а 1–3.2 и 1б 3.3–4", "inside a bar")
        XCTAssertNil(PolkaPhraseCue.splitWords(first, at: 0, beats: beats, text: russian), "nothing before its start")
        XCTAssertNil(PolkaPhraseCue.splitWords(first, at: tick(bar: 3), beats: BarBeats(), text: russian))
    }

    /// A phrase from a pickup: the first part's bars are written as the screen writes a pickup, with the beat it starts
    /// on («0.3–1», `barsSpan`; kit, «Такты числами»), never «0–1».
    func testSplitWritesAPickupWithItsBeat() throws {
        let pickup = BarBeats(marks: (0...4).map { BarBeats.Mark(at: Double($0 * bar), place: BarBeat(bar: $0, beat: $0 == 0 ? 3 : 1)) })
        let first = try XCTUnwrap(try phrases().place(phrase: 1, part: nil))
        XCTAssertEqual(PolkaPhraseCue.splitWords(first, at: Double(2 * bar), beats: pickup, text: russian), "станет 1а 0.3–1 и 1б 2–3")
    }

    /// Sight-reading shows no boundaries, so the pencil is put away as it starts: no touch there sets or takes one.
    func testSightReadingPutsThePencilAway() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let session = PolkaPieceSession(piece: piece)
        session.score.scorePage = RecordingScorePage()
        session.phrases.setPencil(true)
        XCTAssertTrue(session.score.phraseSigns.tool)
        session.startSightReading()
        defer { session.endSightReading() }
        XCTAssertFalse(session.score.phraseSigns.tool, "the boundary tool is off in sight-reading")
    }

    /// Brief 4.3.19: a phrase's boundary moved over parts takes their boundaries with it, and the notice says how many.
    func testThePartsAnEditTookAreCounted() {
        XCTAssertEqual(PolkaPhraseCue.partsLost(before: [1920, 5760], after: [1920], edited: nil), 1)
        XCTAssertEqual(PolkaPhraseCue.partsLost(before: [1920], after: [], edited: 1920), 0, "the boundary taken away itself")
        XCTAssertEqual(PolkaPhraseCue.partsLost(before: [1920], after: [2400], edited: 1920), 0, "a part's boundary moved")
        XCTAssertEqual(PolkaPhraseCue.partsLost(before: [], after: [960], edited: nil), 0)
    }

    // MARK: - «Фразы» and two places side by side

    /// «Фразы» lists every phrase in order, a divided one with its parts under it; the unmarked rest is no row.
    func testTheMapListsEachPhraseAndItsPartsAndNeverTheUnmarkedRest() throws {
        let rows = PolkaPhraseMap.rows(try phrases())
        XCTAssertEqual(rows.map(\.number), ["1", "2", "2а", "2б", "3"])
        XCTAssertEqual(PolkaPhraseMap.rows(nil).count, 0)
    }

    /// Two rows are marked to stand side by side: a touch marks or unmarks, a third takes the place of the first
    /// marked, and the pair stands in the piece's order, a phrase before its own part.
    func testTwoRowsAreMarkedAndStandInThePiecesOrder() throws {
        let rows = PolkaPhraseMap.rows(try phrases())
        var marked = PolkaPhraseMap.marked([], touching: rows[4])
        XCTAssertNil(PolkaPhraseMap.pair(marked), "one is no pair")
        marked = PolkaPhraseMap.marked(marked, touching: rows[0])
        XCTAssertEqual(PolkaPhraseMap.pair(marked)?.map(\.number), ["1", "3"])
        marked = PolkaPhraseMap.marked(marked, touching: rows[2])
        XCTAssertEqual(marked.map(\.number), ["1", "2а"], "the third in place of the first marked")
        XCTAssertEqual(PolkaPhraseMap.marked(marked, touching: rows[0]).map(\.number), ["2а"], "a marked one is unmarked")
        XCTAssertEqual(PolkaPhraseMap.pair([rows[2], rows[1]])?.map(\.number), ["2", "2а"])
        XCTAssertEqual(PolkaPieceCompare.title([rows[0], rows[4]], text: russian), "Фразы 1 и 3 рядом")
        XCTAssertEqual(PolkaPieceCompare.title([rows[0], rows[3]], text: russian), "1 и 2б рядом")
        let shown = PolkaPieceCompare.shown(rows[3], beats: beats, text: russian)
        XCTAssertEqual(shown, PolkaComparedPlace(number: "2б", title: "Часть 2б", ticks: 11520..<15360, address: BarSpan(7, 8), listen: "Слушать часть 2б"))
    }

    /// The bars of two places that differ, by each place's own numbers: those whose notes are other, those with no
    /// partner, and which bars of each excerpt are framed.
    func testTheBarsThatDifferAreNamedAndFramedInEachPlace() {
        let answer = PlacesCompareAnswer(bars: [.init(first: 5, second: 20, same: true), .init(first: 6, second: 21, same: false),
                                                .init(first: 7, second: 22, same: true), .init(first: nil, second: 23, same: false)], same: 2)
        XCTAssertEqual(answer.other(second: false), [6])
        XCTAssertEqual(answer.other(second: true), [21])
        XCTAssertEqual(answer.alone(second: false), [])
        XCTAssertEqual(answer.alone(second: true), [23])
        XCTAssertEqual(answer.framed(second: false, from: 5), [1])
        XCTAssertEqual(answer.framed(second: true, from: 20), [1, 3])
    }

    /// The bars engraved on their own: a row's start asks for the top staff, a place beside another for every staff,
    /// both in the key shown; the page names the bars to frame and the dark theme.
    func testAnExcerptAsksForItsBarsAndItsPageNamesTheFramedOnes() {
        XCTAssertEqual(PolkaNotesExcerpt.request(bars: 5...6, layout: .start, semitones: 0), #"{"bars":{"first":5,"last":6},"staff":"top"}"#)
        XCTAssertEqual(PolkaNotesExcerpt.request(bars: 5...8, layout: .across(width: 600), semitones: -2), #"{"bars":{"first":5,"last":8},"semitones":-2}"#)
        let excerpt = PolkaNotesExcerpt(svg: "<svg/>", width: 300, height: 60)
        XCTAssertEqual(excerpt.height(at: 600), 120)
        XCTAssertTrue(excerpt.page(framed: [1, 3], dark: true).contains(#"<html data-polka-theme="dark">"#))
        XCTAssertTrue(excerpt.page(framed: [1, 3], dark: false).contains(#"<body data-framed="1,3"><svg/></body>"#))
        XCTAssertTrue(excerpt.page(framed: [], dark: false).hasPrefix("<!doctype html><html><head>"))
    }

    /// The pencil's first-open line: at most once for a piece with no phrases, never before the phrases are read, and
    /// never in any piece once it is over (kit rules of 22.12, Andrei's answer 7).
    func testThePencilsLineShowsOnceForAPieceWithNoPhrases() throws {
        let none = try XCTUnwrap(PiecePhrases(answer: #"{"phrases": [], "remembered": null, "state": {"ends": [], "cuts": [], "names": [], "partNames": [], "remembered": null}, "sections": []}"#))
        XCTAssertTrue(PolkaPencilHint.shows(phrases: none, seen: false, over: false))
        XCTAssertFalse(PolkaPencilHint.shows(phrases: none, seen: true, over: false))
        XCTAssertFalse(PolkaPencilHint.shows(phrases: none, seen: false, over: true), "over: not in a piece that has not shown it either")
        XCTAssertFalse(PolkaPencilHint.shows(phrases: nil, seen: false, over: false), "not before the phrases are read")
        XCTAssertFalse(PolkaPencilHint.shows(phrases: try phrases(), seen: false, over: false), "a piece with phrases needs no line")
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaPhraseCueTests"))
        defer { defaults.removePersistentDomain(forName: "PolkaPhraseCueTests") }
        XCTAssertFalse(ViewStates.pencilHintSeen("p_1", in: defaults))
        ViewStates.keepPencilHintSeen("p_1", in: defaults)
        XCTAssertTrue(ViewStates.pencilHintSeen("p_1", in: defaults))
        XCTAssertFalse(ViewStates.pencilHintSeen("p_2", in: defaults), "each piece its own")
        XCTAssertFalse(ViewStates.pencilHintOver(in: defaults), "a line shown in one piece does not end it for the others")
        ViewStates.keepPencilHintOver(in: defaults)
        XCTAssertTrue(ViewStates.pencilHintOver(in: defaults), "one setting of the device, whatever the piece")
    }

    /// Andrei's answer 7 of 22.12: the line's × ends it for every piece, and so does the musician's first own boundary
    /// in any piece, set now or found in a piece as it opens; a boundary moved or taken away is none set.
    func testThePencilsLineIsOverForEveryPieceAfterItsCrossOrAnOwnBoundary() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let session = PolkaPieceSession(piece: piece)
        session.score.scorePage = RecordingScorePage()
        session.wire()

        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaPencilHintTests"))
        defer { defaults.removePersistentDomain(forName: "PolkaPencilHintTests") }
        session.phrases.endPencilHint(in: defaults)
        XCTAssertTrue(ViewStates.pencilHintOver(in: defaults), "the × ends it for every piece")
        XCTAssertFalse(session.phrases.pencilHint)

        // A boundary set with the pencil's tool, as the page tells it (`PhraseSignsModel.boundaryEdited`): the device's
        // own setting, put back as it was after the test.
        let standard = UserDefaults.standard
        let was = standard.object(forKey: ViewStates.pencilHintOverKey)
        defer { standard.set(was, forKey: ViewStates.pencilHintOverKey) }
        standard.removeObject(forKey: ViewStates.pencilHintOverKey)
        session.score.phraseSigns.boundaryEdited?(.move(from: 1920, to: 3840), nil)
        session.score.phraseSigns.boundaryEdited?(.remove(3840), nil)
        XCTAssertFalse(ViewStates.pencilHintOver(), "only a boundary set is the musician's first")
        session.score.phraseSigns.boundaryEdited?(.set(1920), nil)
        XCTAssertTrue(ViewStates.pencilHintOver(), "the first own boundary ends the line everywhere")

        // A piece that opens with own phrases: the musician has set boundaries, so the line is over on this iPad.
        let fresh = try XCTUnwrap(UserDefaults(suiteName: "PolkaPencilHintOpenTests"))
        defer { fresh.removePersistentDomain(forName: "PolkaPencilHintOpenTests") }
        session.phrases.offerPencilHint(in: fresh)
        XCTAssertFalse(ViewStates.pencilHintOver(in: fresh), "not before the phrases are read")
        KitPiece.markPhrases(of: piece.id)
        await session.score.selectionModel.loadPhrases(of: piece.id)
        session.phrases.offerPencilHint(in: fresh)
        XCTAssertTrue(ViewStates.pencilHintOver(in: fresh))
        XCTAssertFalse(session.phrases.pencilHint)
    }

    /// Andrei's answer 6 of 22.12: Undo brings a boundary back with the phrases' names, so the state a step keeps and
    /// sends back to music-core (`phrases.edit` "restore") carries the phrases' and the parts' names whole.
    func testAStepOfUndoCarriesThePhrasesAndThePartsNames() throws {
        let state = PhraseState(ends: [7680, 15360], cuts: [11520], names: [.init(at: 0, name: "тема"), .init(at: 7680, name: "ответ")],
                                partNames: [.init(at: 11520, name: "повтор")], remembered: nil)
        let sent = try JSONDecoder().decode(PhraseState.self, from: Data(state.json.utf8))
        XCTAssertEqual(sent, state)
        XCTAssertEqual(sent.names.map(\.name), ["тема", "ответ"])
        XCTAssertEqual(sent.partNames.map(\.name), ["повтор"])
    }

    /// Andrei's answer 5 of 22.12 (canvas F-02, F-10, T-01): the shelf's block and a panel's row name an own phrase or
    /// part «Фраза 2», «Часть 2б» over its bars in numerals; any other place goes by its bars alone, «10–13», never
    /// by their count («4 такта»), with nothing under them.
    func testAPlaceThatIsNoOwnPhraseGoesByItsBarsAlone() throws {
        let phrases = try phrases()
        let second = try XCTUnwrap(phrases.place(phrase: 2, part: nil))
        XCTAssertEqual(PlaceName.of(second, at: BarSpan(5, 8), titled: true, russian), PlaceName(name: "Фраза 2", bars: "5–8", own: true))
        let part = try XCTUnwrap(phrases.place(selected: 11520..<15360))
        XCTAssertEqual(PlaceName.of(part, at: BarSpan(7, 8), titled: false, russian), PlaceName(name: "Часть 2б", bars: "7–8", own: true))
        let theme = try XCTUnwrap(phrases.place(phrase: 1, part: nil))
        XCTAssertEqual(PlaceName.of(theme, at: BarSpan(1, 4), titled: true, russian).name, "тема", "the shelf: a named one by its name alone")
        XCTAssertEqual(PlaceName.of(theme, at: BarSpan(1, 4), titled: false, russian).name, "Фраза 1", "a panel's row: by its number")
        XCTAssertEqual(PlaceName.of(nil, at: BarSpan(10, 13), titled: true, russian), PlaceName(name: "10–13", bars: "", own: false))
        XCTAssertEqual(PlaceName.of(nil, at: BarSpan(10, 13), titled: false, UIText(language: "en")).name, "10–13")
        XCTAssertEqual(PlaceName.of(nil, at: BarSpan(8, 8), titled: true, russian).name, "8.", "one bar by its number with a point")
        XCTAssertEqual(PlaceName.of(nil, at: BarSpan(0, 4, pickup: BarBeat(bar: 0, beat: 3)), titled: true, russian).name, "0.3–4", "from a pickup")
    }

    /// Kit rules of 22.12, «Новые токены»: an own name longer than 11 characters goes on two lines in
    /// `hand-place-long` instead of being cut; a shorter one stays on one line in `hand-place`.
    func testALongOwnNameTakesTwoLinesInThePlaceBlock() {
        XCTAssertEqual(PolkaMeasure.placeNameLong, 11)
        XCTAssertFalse(PolkaPlaceBlock.long("тема снова"), "10 characters")
        XCTAssertFalse(PolkaPlaceBlock.long("тема снова!"), "11 characters: not longer")
        XCTAssertTrue(PolkaPlaceBlock.long("светлая середина"))
        XCTAssertEqual(PolkaType.handPlaceLong.size, 20)
        XCTAssertEqual(PolkaType.handPlaceLong.lineHeight, 0.85)
        XCTAssertEqual(PolkaType.pageNumber.size, 14)
        XCTAssertEqual(PolkaType.pageNumber.weight, 400, "the page number in the open strip")
    }

    // MARK: - What the page draws and asks

    /// The pencil's tool asks music-core for what its tap or drag means.
    func testABoundaryEditIsAPhrasesEdit() {
        XCTAssertEqual(PhraseBoundaryEdit.set(1920).request, #"{"start": 1920}"#)
        XCTAssertEqual(PhraseBoundaryEdit.remove(3840).request, #"{"remove": 3840}"#)
        XCTAssertEqual(PhraseBoundaryEdit.move(from: 3840, to: 2880).request, #"{"move": {"from": 3840, "to": 2880}}"#)
    }

    /// A dragged boundary's words name the bars: each bar's start once, with its printed number.
    func testEachBarStartsOnce() {
        let starts = PhraseSignsModel.numberedBars(beats)
        XCTAssertEqual(starts.count, 12)
        XCTAssertEqual(starts.first?["at"] as? Double, 0)
        XCTAssertEqual(starts.last?["bar"] as? Int, 12)
        XCTAssertEqual(starts[1]["at"] as? Double, 1920)
    }

    /// The signs: each phrase with its end, its label and its parts; the boundary tool only while the pencil is on.
    func testThePageIsGivenThePhrasesSignsAndTheToolWhileItIsOn() async throws {
        let example = try XCTUnwrap(OpenPiece.example, "the example piece is in the app")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let score = ScoreController()
        score.scorePage = RecordingScorePage()
        score.show(piece, dark: false)
        KitPiece.markPhrases(of: piece.id)
        await score.selectionModel.loadPhrases(of: piece.id)
        let units = try XCTUnwrap(score.selectionModel.phrases?.units)
        let marks = try XCTUnwrap(score.phraseSigns.marks["phrases"] as? [[String: Any]])
        XCTAssertEqual(marks.compactMap { $0["end"] as? Double }, units.map(\.end), "the comma stands at each phrase's end")
        XCTAssertEqual(marks.first?["label"] as? String, PhrasePlace(unit: units[0]).spoken(in: score.phraseSigns.barBeats, score.text))
        XCTAssertNil(score.phraseSigns.marks["tool"], "no boundary tool until the pencil is on")
        score.phraseSigns.tool = true
        XCTAssertEqual(score.phraseSigns.marks["tool"] as? Bool, true)
        XCTAssertNotNil(score.phraseSigns.marks["boundary"])

        // After the last boundary the piece is unmarked (Andrei, 22.12): the page is told where the piece ends, the
        // tool's last stop, and a boundary set there closes the last phrase, which Undo opens again.
        let rest = try XCTUnwrap(score.selectionModel.phrases?.unmarked, "as music-core answers it")
        XCTAssertEqual(rest.lowerBound, units.last?.end)
        XCTAssertEqual(score.phraseSigns.marks["end"] as? Double, rest.upperBound)
        let closed = await score.phraseSigns.editPhrases(PhraseBoundaryEdit.set(rest.upperBound).request)
        XCTAssertTrue(closed)
        XCTAssertNil(score.selectionModel.phrases?.unmarked, "nothing is unmarked after a boundary at the piece's end")
        XCTAssertEqual(score.selectionModel.phrases?.units.last?.end, rest.upperBound)
        XCTAssertEqual(score.phraseSigns.marks["end"] as? Double, rest.upperBound, "the piece ends where the last phrase is closed")
        let opened = await score.phraseSigns.stepPhraseEdit(redo: false)
        XCTAssertTrue(opened)
        XCTAssertEqual(score.selectionModel.phrases?.unmarked, rest)

        // «Разделить здесь», then Undo after the place stopped at was kept: the step is not refused for it.
        let second = units[1]
        let inside = second.onset + ((second.end - second.onset) / 2).rounded()
        let divided = await score.phraseSigns.editPhrases(facadeRequest(["split": Int(inside)]))
        XCTAssertTrue(divided)
        let parts = try XCTUnwrap(score.selectionModel.phrases?.unit(2)?.parts)
        XCTAssertEqual(parts.count, 2, "the phrase has two parts")
        let drawn = try XCTUnwrap((score.phraseSigns.marks["phrases"] as? [[String: Any]])?[1]["parts"] as? [[String: Any]])
        XCTAssertEqual(drawn.compactMap { $0["tick"] as? Double }, parts.map(\.onset))
        await score.selectionModel.rememberPhrase(in: piece.id, at: second.onset)
        XCTAssertEqual(score.selectionModel.phrases?.rememberedPlace?.unit.number, 2)
        XCTAssertTrue(score.selectionModel.phraseSteps.canUndo)
        let undone = await score.phraseSigns.stepPhraseEdit(redo: false)
        XCTAssertTrue(undone, "the place stopped at is no step, and no reason to refuse one")
        XCTAssertEqual(score.selectionModel.phrases?.unit(2)?.parts.count, 0)
        XCTAssertEqual(score.selectionModel.phrases?.rememberedPlace?.unit.number, 2, "and Undo keeps it")
        XCTAssertFalse(score.selectionModel.phraseSteps.canUndo, "keeping the place stopped at made no step")
    }
}
