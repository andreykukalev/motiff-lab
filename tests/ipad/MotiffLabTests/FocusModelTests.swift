import XCTest

@testable import MotiffLab

/// FocusModel (S3, ADR 0031 section 3) on the kit's piece open in music-core, selected through SelectionModel: the play
/// range is the selection's span and goes with it; a version's notes are kept until the notes change, and read again in
/// another key.
@MainActor
final class FocusModelTests: XCTestCase {
    private var piece: Int32 = 0
    private var selection: SelectionModel!
    private var focus: FocusModel!

    override func setUp() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let opened = try XCTUnwrap(facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: nil)))
        piece = Int32(opened["piece"] as? Int ?? 0)
        XCTAssertGreaterThan(piece, 0)
        selection = SelectionModel()
        focus = FocusModel(selection: selection)
    }

    override func tearDown() async throws {
        MusicCore.close(piece: piece)
    }

    private func select(_ onset: Double, _ end: Double) async throws -> ScoreSelection {
        let request = "{\"span\": {\"onset\": \(Int(onset)), \"end\": \(Int(end))}}"
        let taken = await selection.select(in: piece, request: request, gesture: nil, step: false, picked: false, replaces: false)
        XCTAssertTrue(taken, "music-core takes the span")
        return try XCTUnwrap(selection.selection)
    }

    func testThePlayRangeIsTheSelectionsSpanAndGoesWithIt() async throws {
        focus.updatePlayRange()
        XCTAssertNil(focus.playRange, "nothing plays for no selection")
        let chosen = try await select(0, 1920)
        XCTAssertNil(focus.playRange, "the play range waits for the root's call, after the page shows the selection")
        focus.updatePlayRange()
        XCTAssertEqual(focus.playRange, FocusModel.PlayRange(selection: chosen, range: chosen.onset..<chosen.end))
        selection.answered(nil)
        focus.updatePlayRange()
        XCTAssertNil(focus.playRange)
    }

    func testAVersionsNotesAreKeptUntilTheNotesChange() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let request = facadeRequest(["name": "Official", "file": example.data.base64EncodedString(), "fileName": example.fileName])
        var shelf = VersionShelf()
        XCTAssertTrue(shelf.read(performance: MusicCore.call(piece: piece, "performance.add", request)))
        let id = try XCTUnwrap(shelf.shownId)
        let read = await focus.versionNotes(of: id, in: piece, moved: 0)
        let notes = try XCTUnwrap(read)
        XCTAssertFalse(notes.isEmpty, "the version's notes to hear")
        // Another key chosen (v1.10, E-key-12): the version's notes are read again, moved as the pages are.
        let moved = await focus.versionNotes(of: id, in: piece, moved: 3)
        XCTAssertEqual(moved?.map(\.pitch), notes.map { $0.pitch + 3 }, "the version sounds in the key shown")
        let back = await focus.versionNotes(of: id, in: piece, moved: 0)
        XCTAssertEqual(back, notes, "and as written again")

        _ = MusicCore.call(piece: piece, "sources.notes.remove", facadeRequest(["id": id]))
        let kept = await focus.versionNotes(of: id, in: piece, moved: 0)
        XCTAssertEqual(kept, notes, "kept, not read again")
        focus.forgetVersionNotes()
        let again = await focus.versionNotes(of: id, in: piece, moved: 0)
        XCTAssertEqual(again, [], "read again once forgotten: the version is gone")
    }
}
