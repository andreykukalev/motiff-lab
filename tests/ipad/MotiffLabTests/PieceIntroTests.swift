import XCTest
@testable import MotiffLab

/// «Знакомство» (v1.15 doors, part 3): offered on the first open of a piece with notes and no work in it, once a file on
/// this iPad; its words are music-core's numbers, each part left out where music-core says nothing of it.
@MainActor
final class PieceIntroTests: XCTestCase {
    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "piece-intro-\(UUID().uuidString)")!
    }

    /// The example piece with notes and no work in it, saved to a project file of its own: what «Знакомство» is offered on.
    private func saved() async throws -> OpenPiece {
        let example = try XCTUnwrap(OpenPiece.example)
        var piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        let id = piece.id
        addTeardownBlock { _ = MusicCore.close(piece: id) }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).motiff.json")
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        try await ProjectFiles.save(piece: piece.id, to: file)
        piece.file = file
        return piece
    }

    func testThePieceNeverWorkedOnIsOfferedItOnceOnThisIPad() async throws {
        let piece = try await saved()
        let store = defaults()

        let intro = PieceIntro(defaults: store)
        await intro.read(piece, selected: false)
        XCTAssertTrue(intro.neverWorked, "a piece just added holds no work")
        XCTAssertTrue(intro.offered, "its first open offers the line")
        XCTAssertTrue(intro.fillsMap, "«Карта пьесы» filled")
        intro.openedMap()
        XCTAssertFalse(intro.fillsMap, "the map seen this visit")
        intro.keepShown()
        intro.finish()
        XCTAssertFalse(intro.offered, "✕, «Я её знаю» or the first selection: gone")

        let again = PieceIntro(defaults: store)
        await again.read(piece, selected: false)
        XCTAssertTrue(again.fillsMap, "«Карта пьесы» is filled again on the next visit")
        XCTAssertFalse(again.offered, "shown once a file on this iPad")

        let selected = PieceIntro(defaults: defaults())
        await selected.read(piece, selected: true)
        XCTAssertFalse(selected.offered, "not where the piece opened with a selection")
    }

    /// E-doors-12: the first selection ends the line at the workspace, its state's one owner, so also while the first hints
    /// hold the strip and the line is not drawn.
    func testTheFirstSelectionEndsItWhereverTheStripIs() async throws {
        let piece = try await saved()
        let workspace = ScoreWorkspace(piece: piece)
        await workspace.intro.read(piece, selected: false)
        XCTAssertTrue(workspace.intro.offered)
        workspace.selectionChanged(nil)
        XCTAssertTrue(workspace.intro.offered, "nothing selected: it stays")
        workspace.selectionChanged(ScoreSelection(onset: 0, end: 1920, firstBar: 1, lastBar: 1))
        XCTAssertFalse(workspace.intro.offered, "a piece other than Für Elise: no hints hold it, the selection ends it")
    }

    func testAViewShownOverThePieceOrAPieceWithNoFileHasNoLine() async throws {
        let example = try XCTUnwrap(OpenPiece.example)
        var piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let intro = PieceIntro(defaults: defaults())
        await intro.read(piece, selected: false)
        XCTAssertFalse(intro.offered, "no project file, nothing to keep it by")
        piece.file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).motiff.json")
        piece.shownOnly = true
        await intro.read(piece, selected: false)
        XCTAssertFalse(intro.offered, "a view shown over the piece")
        XCTAssertFalse(intro.neverWorked)
    }

    func testWorkIsMarksBookmarksDraftsOrAGuitarVersion() throws {
        let none = try XCTUnwrap(PieceSummary(answer: #"{"project": {"marks": 0, "bookmarks": 0}}"#))
        XCTAssertFalse(PieceIntro.worked(none))
        for project in [#"{"marks": 2}"#, #"{"bookmarks": 1}"#, #"{"guitar": true}"#] {
            let summary = try XCTUnwrap(PieceSummary(answer: #"{"project": \#(project)}"#))
            XCTAssertTrue(PieceIntro.worked(summary), project)
        }
        let drafts = try XCTUnwrap(PieceSummary(answer: #"{"project": {}, "drafts": [{"id": "d1"}]}"#))
        XCTAssertTrue(PieceIntro.worked(drafts), "a draft")
    }

    func testTheLineSaysMusicCoresNumbers() throws {
        let newBars = (1...41).map(String.init).joined(separator: ", ")
        let map = try XCTUnwrap(DnaMap(answer: """
            {"firstBar": 1, "lastBar": 106,
             "form": {"sections": [{"id": "A"}, {"id": "B"}, {"id": "A2"}, {"id": "C"}]},
             "newMaterial": {"bars": [\(newBars)]},
             "work": {"repeatsCounted": true, "places": [
               {"number": 1, "passage": {"firstBar": 31, "lastBar": 37}, "place": "Середина раздела B"},
               {"number": 0, "passage": {"firstBar": 50, "lastBar": 50}, "place": "Начало раздела A2"},
               {"number": 2, "passage": {"firstBar": 79, "lastBar": 81}, "place": "Конец раздела C, перед возвращением A"}]}}
            """))
        let ru = UIText(language: "ru")
        XCTAssertEqual(PieceIntroStrip.lines(map, phrases: 12, text: ru), ["4 раздела, 12 фраз. Новых тактов около 41 из 106, остальное повторы."])
        XCTAssertEqual(PieceIntroStrip.lines(map, phrases: 1, text: UIText(language: "en")),
                       ["4 sections, 1 phrase. About 41 of 106 bars are new, the rest are repeats."])
        // The main places by their role in the form, their bars after it, small (Andrei 2026-12-07 20:53Z).
        XCTAssertEqual(PieceIntroStrip.work(map, text: ru), [
            .init(words: "Работа: "), .init(words: "Середина раздела B"), .init(words: "такты 31–37", small: true),
            .init(words: "; "), .init(words: "Конец раздела C, перед возвращением A"), .init(words: "такты 79–81", small: true),
            .init(words: "."),
        ])
        let formless = try XCTUnwrap(DnaMap(answer: """
            {"firstBar": 1, "lastBar": 20, "work": {"repeatsCounted": true, "places": [
               {"number": 1, "passage": {"firstBar": 2, "lastBar": 3}}, {"number": 2, "passage": {"firstBar": 9, "lastBar": 9}}]}}
            """))
        XCTAssertEqual(PieceIntroStrip.work(formless, text: UIText(language: "en")).map(\.words).joined(), "Work: bars 2–3, bar 9.",
                       "no form: the bars name the places")

        let heard = try XCTUnwrap(DnaMap(answer: #"{"firstBar": 1, "lastBar": 20, "form": {"sections": [{"id": "A"}]}, "work": {"repeatsCounted": false}}"#))
        XCTAssertEqual(PieceIntroStrip.lines(heard, phrases: 0, text: ru), ["1 раздел."], "no repeats claimed of notes heard in a recording")
        XCTAssertEqual(PieceIntroStrip.lines(nil, phrases: 3, text: ru), ["3 фразы."], "before the map is read")
        XCTAssertEqual(PieceIntroStrip.lines(nil, phrases: 0, text: ru), [])
        XCTAssertEqual(PieceIntroStrip.work(heard, text: ru), [], "no main place")
    }
}
