import XCTest

@testable import MotiffLab

/// SEL-05, SEL-06, SEL-07 and VIEW-22 (docs/ux-baseline.md; the plan of 1.15 «Путь фразы», items 1, 3, 4 and 5, Andrei's
/// «реализуй как понял» of 2026-12-07 18:32 UTC; built in 1.15 by the doors lane, #962; the plan of 1.16 «Как сыграть»,
/// item 4, Andrei's «1.16 давай» of 2026-12-08 01:03 UTC, built by the path lane, #967): the doors on the shelf, «Дальше»
/// by the selection's own length, the one door filled once the selection was heard whole, the doors passed kept with the
/// piece and «Продолжить · …», and «Знакомство» on a piece's first open, in Russian, through their rules over the
/// selection, the piece's phrases, music-core's map and its path memory. The shelf drawn, its room, the strip and the
/// sound are the walk's and the device's.
@MainActor
final class DoorsBaselineTests: XCTestCase {
    private let russian = UIText(language: "ru")
    /// The pieces opened in music-core for a test, and the project files it saved.
    private var opened: [Int32] = []
    private var files: [URL] = []

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
        for file in files { try? FileManager.default.removeItem(at: file) }
        files = []
    }

    /// SEL-05: over notes «Сам», «Как сыграть», «Понять», «Своё» and «Дальше», in that order (v1.18 «Сначала сам»: «Сам»
    /// first), on a guitar version without «Сам» (the plan of 1.18, default 8); on a
    /// view shown over the piece «Своё» (its «Черновик») and «Дальше», on a draft's view «Дальше» alone; with nothing
    /// selected the piece's «Карта пьесы» and «С фразы N», or «Продолжить · …» in its place once the piece remembers a place
    /// worked at, also with no phrases found (v1.16). «Своё» holds three; «Фокус», «Аппликатура» and «Черновик» are in
    /// «Ещё…», «Аппликатура» not on a guitar version.
    func testSEL05TheDoorsStandWhereTheSelectionsActionsStood() {
        let notes = SelectionActions.offered(viewOnly: false, notes: true, guitar: false)
        XCTAssertEqual(SelectionActions.doors(offered: notes, key: true, draft: true, guitar: false),
                       [.tryFirst, .howToPlay, .understand, .own, .next])
        let guitar = SelectionActions.offered(viewOnly: false, notes: true, guitar: true)
        XCTAssertEqual(SelectionActions.doors(offered: guitar, key: false, draft: true, guitar: true), [.howToPlay, .understand, .own, .next],
                       "a guitar version: no «Сам»")
        let shownOver = SelectionActions.offered(viewOnly: true, notes: true, guitar: false)
        XCTAssertEqual(SelectionActions.doors(offered: shownOver, key: false, draft: true, guitar: false), [.own, .next], "Notes shown over the piece")
        XCTAssertEqual(SelectionActions.doors(offered: shownOver, key: false, draft: false, guitar: false), [.next], "a draft's view")
        XCTAssertEqual(SelectionActions.pieceDoors(phrases: true), [.map, .fromPhrase], "nothing selected")
        XCTAssertEqual(SelectionActions.pieceDoors(phrases: false), [.map], "no phrases: the map alone")
        XCTAssertEqual(SelectionActions.pieceDoors(phrases: true, goOn: true), [.map, .goOn], "a place remembered: «Продолжить» for «С фразы N»")
        XCTAssertEqual(SelectionActions.pieceDoors(phrases: false, goOn: true), [.map, .goOn], "also with no phrases found")
        XCTAssertEqual(russian.format("doors.goOn", "середина A"), "Продолжить · середина A", "the place's short name, music-core's")

        XCTAssertEqual(["doors.tryFirst", "doors.howToPlay", "doors.understand", "doors.own", "doors.next"].map { russian[$0] },
                       ["Сам", "Как сыграть", "Понять", "Своё", "Дальше"])
        XCTAssertEqual([russian["dna.title"], russian.format("doors.fromPhrase", "3")], ["Карта пьесы", "С фразы 3"])
        XCTAssertEqual(["doors.try", "doors.otherKey", "menu.draft"].map { russian[$0] }, ["Попробовать", "Другая тональность", "Черновик"],
                       "«Своё»")
        XCTAssertEqual(["focus.enter", "fingering.menu", "menu.moreWord"].map { russian[$0] }, ["Фокус", "Аппликатура", "Ещё…"])
        XCTAssertTrue(SelectionActions.offersFingering(notes: true, guitar: false))
        XCTAssertFalse(SelectionActions.offersFingering(notes: true, guitar: true), "no «Аппликатура» on a guitar version")
    }

    /// SEL-06: «Дальше» goes on by the bars the selection touches: bars 9–10 offer the next two, 11–12, and the two with
    /// them, 9–12; at the piece's end both stand dimmed and say why; a found phrase selected exactly goes on by phrases.
    /// «С фразы N» is the phrase the music stands in, else the first.
    func testSEL06NextGoesOnByTheSelectionsOwnLength() throws {
        let bars9to10 = ScoreSelection(onset: 15_360, end: 19_200, firstBar: 9, lastBar: 10)
        let next = SelectionNext.items(selection: bars9to10, lastBar: 32, phrases: nil, text: russian)
        XCTAssertEqual(next.items.map(\.words), ["Следующие 2 такта", "Вместе со следующими 2 тактами"])
        XCTAssertEqual(next.items.map(\.target), [.bars(11, 12), .bars(9, 12)])
        XCTAssertNil(next.why)
        let atEnd = SelectionNext.items(selection: ScoreSelection(onset: 0, end: 1, firstBar: 31, lastBar: 32), lastBar: 32, phrases: nil,
                                        text: russian)
        XCTAssertEqual(atEnd.items.map(\.target), [nil, nil], "the piece's end: dimmed")
        XCTAssertEqual(atEnd.why, "Дальше нот нет: это конец пьесы.")

        let phrases = try XCTUnwrap(PiecePhrases(answer: """
            {"units": [{"number": 1, "firstBar": 1, "lastBar": 4, "onset": 0, "end": 7680},
                       {"number": 2, "firstBar": 5, "lastBar": 8, "onset": 7680, "end": 15360}], "anchors": [], "unmatched": 0}
            """))
        let phrase1 = ScoreSelection(onset: 0, end: 7680, firstBar: 1, lastBar: 4)
        let byPhrase = SelectionNext.items(selection: phrase1, lastBar: 32, phrases: phrases, text: russian)
        XCTAssertEqual(byPhrase.items.map(\.words), ["К фразе 2", "Вместе с фразой 2"])
        XCTAssertEqual(byPhrase.items.map(\.target), [.span(7680..<15_360), .span(0..<15_360)])
        XCTAssertEqual(SelectionNext.startPhrase(phrases, at: 9000)?.number, 2, "«С фразы N»: where the music stands")
        XCTAssertEqual(SelectionNext.startPhrase(phrases, at: 99_999)?.number, 1, "else the first")
    }

    /// SEL-07: no door is filled before the selection has sounded whole; then the first not opened for it, never one in
    /// «Ещё…»; a stop half way is not heard whole; a new selection starts over. With nothing selected «Карта пьесы» is
    /// filled only on a piece never worked on, until its map is opened.
    func testSEL07OneDoorIsFilledOnceTheSelectionWasHeardWhole() {
        let doors: [SelectionActions.Action] = [.howToPlay, .understand, .own, .next]
        let path = DoorPath()
        path.start(ScoreSelection(onset: 7680, end: 15_360, firstBar: 5, lastBar: 8))
        XCTAssertNil(SelectionActions.emphasised(doors, shown: 4, path: (path.heard, path.opened), fillsMap: false), "not heard yet")
        for tick in stride(from: 7680.0, through: 15_300, by: 60) { path.hear(tick, playing: true) }
        XCTAssertTrue(path.heard, "played from its start to its end")
        XCTAssertEqual(SelectionActions.emphasised(doors, shown: 4, path: (path.heard, path.opened), fillsMap: false), .howToPlay)
        path.open(.howToPlay)
        XCTAssertEqual(SelectionActions.emphasised(doors, shown: 4, path: (path.heard, path.opened), fillsMap: false), .understand,
                       "the first not opened")
        XCTAssertNil(SelectionActions.emphasised(doors, shown: 1, path: (path.heard, path.opened), fillsMap: false), "never one in «Ещё…»")
        path.start(ScoreSelection(onset: 15_360, end: 23_040, firstBar: 9, lastBar: 12))
        XCTAssertFalse(path.heard, "a new selection starts over")
        XCTAssertEqual(path.opened, [])

        var halfWay = WholeHearing(7680..<15_360)
        for tick in stride(from: 7680.0, through: 11_000, by: 60) { halfWay.hear(tick, playing: true) }
        halfWay.hear(11_000, playing: false)
        XCTAssertFalse(halfWay.heard, "stopped half way")

        XCTAssertEqual(SelectionActions.emphasised([.map, .fromPhrase], shown: 2, path: nil, fillsMap: true), .map)
        XCTAssertNil(SelectionActions.emphasised([.map, .fromPhrase], shown: 2, path: nil, fillsMap: false), "worked on, or its map opened")
    }

    /// SEL-07, the path memory (v1.16): the doors passed at a place and its being heard whole are kept with the piece in its
    /// project file, through music-core; the piece saved and opened again, the same place selected starts from them, its
    /// next door filled at once, and «Продолжить» stands for the place passed last. Another place starts over; a view only
    /// shown over the piece remembers nothing.
    func testSEL07TheDoorsPassedAreKeptWithThePiece() async throws {
        let example = try XCTUnwrap(OpenPiece.example, "the example piece is in the app")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        opened.append(piece.id)
        let doors: [SelectionActions.Action] = [.howToPlay, .understand, .own, .next]
        let selection = ScoreSelection(onset: 1920, end: 3840, firstBar: 4, lastBar: 6)
        let today = DoorPath()
        await today.load(PieceCore(piece: piece.id), keeping: true)
        XCTAssertEqual(today.memory?.places, [], "a piece never worked on remembers no place")
        today.start(selection)
        for tick in stride(from: 1920.0, through: 3800, by: 30) { today.hear(tick, playing: true) }
        for _ in 0..<100 where today.memory?.latestPlace == nil { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(today.memory?.latestPlace?.doors, ["listen"], "heard whole: kept with the piece")
        today.open(.howToPlay)
        for _ in 0..<100 where today.memory?.latestPlace?.doors != ["listen", "howToPlay"] { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(today.memory?.latestPlace?.doors, ["listen", "howToPlay"], "heard whole and «Как сыграть», kept with the piece")
        XCTAssertEqual(SelectionActions.emphasised(doors, shown: 4, path: (today.heard, today.opened), fillsMap: false), .understand)

        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-elise.motiff.json")
        files.append(file)
        try await ProjectFiles.save(piece: piece.id, to: file)
        let again = try await OpenPiece.open(fileName: file.lastPathComponent, data: try Data(contentsOf: file), language: "ru", title: example.title).get()
        opened.append(again.id)
        let tomorrow = DoorPath()
        await tomorrow.load(PieceCore(piece: again.id), keeping: true)
        let place = try XCTUnwrap(tomorrow.memory?.latestPlace, "the place is in the project file")
        XCTAssertEqual(place.span, 1920.0..<3840.0)
        XCTAssertEqual(SelectionActions.pieceDoors(phrases: true, goOn: tomorrow.memory?.latestPlace != nil), [.map, .goOn],
                       "with nothing selected «Продолжить · …»")
        XCTAssertTrue(russian.format("doors.goOn", place.short).hasPrefix("Продолжить · "), "named by music-core")
        XCTAssertFalse(place.short.isEmpty)
        tomorrow.start(selection)
        XCTAssertTrue(tomorrow.heard, "heard whole there before")
        XCTAssertEqual(tomorrow.opened, [.howToPlay])
        XCTAssertEqual(SelectionActions.emphasised(doors, shown: 4, path: (tomorrow.heard, tomorrow.opened), fillsMap: false), .understand,
                       "the first door not passed, filled at once")
        tomorrow.start(ScoreSelection(onset: 3840, end: 5760, firstBar: 6, lastBar: 8))
        XCTAssertFalse(tomorrow.heard, "another place starts over")
        XCTAssertEqual(tomorrow.opened, [])

        let shown = DoorPath()
        await shown.load(nil, keeping: true)
        shown.start(selection)
        XCTAssertNil(shown.memory, "a view only shown over the piece has no path")
        XCTAssertFalse(shown.heard)
        XCTAssertEqual(shown.opened, [])
    }

    /// VIEW-22: «Знакомство» says the piece in music-core's numbers, the new bars only where repeats are counted, then where
    /// its work is, each place by its role, its bars after it, small; its ways in by their words. Work is marks, bookmarks,
    /// drafts or a guitar version.
    func testVIEW22GettingToKnowItSaysThePieceInNumbersAndWhereItsWorkIs() throws {
        let newBars = (1...20).map(String.init).joined(separator: ", ")
        let map = try XCTUnwrap(DnaMap(answer: """
            {"firstBar": 1, "lastBar": 48, "form": {"sections": [{"id": "A"}, {"id": "B"}, {"id": "A2"}]},
             "newMaterial": {"bars": [\(newBars)]},
             "work": {"repeatsCounted": true, "places": [{"number": 1, "passage": {"firstBar": 21, "lastBar": 24}, "place": "Начало раздела B"}]}}
            """))
        XCTAssertEqual(PieceIntroStrip.lines(map, phrases: 6, text: russian), ["3 раздела, 6 фраз. Новых тактов около 20 из 48, остальное повторы."])
        let work = PieceIntroStrip.work(map, text: russian)
        XCTAssertEqual(work.map(\.words).joined(separator: "|"), "Работа: |Начало раздела B|такты 21–24|.")
        XCTAssertEqual(work.filter(\.small).map(\.words), ["такты 21–24"], "the bars small, after the role")
        let heard = try XCTUnwrap(DnaMap(answer: #"{"firstBar": 1, "lastBar": 48, "form": {"sections": [{"id": "A"}]}, "work": {"repeatsCounted": false}}"#))
        XCTAssertEqual(PieceIntroStrip.lines(heard, phrases: 6, text: russian), ["1 раздел, 6 фраз."], "no repeats claimed of notes heard")
        XCTAssertEqual(["intro.title", "intro.whole", "dna.title", "intro.known", "intro.close"].map { russian[$0] },
                       ["Знакомство", "Целиком", "Карта пьесы", "Я её знаю", "Закрыть знакомство"])
        XCTAssertEqual(russian.format("doors.fromPhrase", "1"), "С фразы 1")

        let none = try XCTUnwrap(PieceSummary(answer: #"{"project": {"marks": 0, "bookmarks": 0}}"#))
        XCTAssertFalse(PieceIntro.worked(none), "no work: «Знакомство» is offered")
        for project in [#"{"marks": 1}"#, #"{"bookmarks": 1}"#, #"{"guitar": true}"#] {
            let summary = try XCTUnwrap(PieceSummary(answer: #"{"project": \#(project)}"#))
            XCTAssertTrue(PieceIntro.worked(summary), project)
        }
        let drafts = try XCTUnwrap(PieceSummary(answer: #"{"project": {}, "drafts": [{"id": "d1"}]}"#))
        XCTAssertTrue(PieceIntro.worked(drafts), "a draft")
    }
}
