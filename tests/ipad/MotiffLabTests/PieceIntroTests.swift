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

    func off_testThePieceNeverWorkedOnIsOfferedItOnceOnThisIPad() async throws {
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

    func off_testAViewShownOverThePieceOrAPieceWithNoFileHasNoLine() async throws {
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

    func off_testWorkIsMarksBookmarksDraftsOrAGuitarVersion() throws {
        let none = try XCTUnwrap(PieceSummary(answer: #"{"project": {"marks": 0, "bookmarks": 0}}"#))
        XCTAssertFalse(PieceIntro.worked(none))
        for project in [#"{"marks": 2}"#, #"{"bookmarks": 1}"#, #"{"guitar": true}"#] {
            let summary = try XCTUnwrap(PieceSummary(answer: #"{"project": \#(project)}"#))
            XCTAssertTrue(PieceIntro.worked(summary), project)
        }
        let drafts = try XCTUnwrap(PieceSummary(answer: #"{"project": {}, "drafts": [{"id": "d1"}]}"#))
        XCTAssertTrue(PieceIntro.worked(drafts), "a draft")
    }
}
