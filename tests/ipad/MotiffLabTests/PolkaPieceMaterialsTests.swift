import XCTest
@testable import MotiffLab

/// What a piece with notes and recordings shows on its screen (2.0 stage 2; canvas B-10, B-75's part for notes and
/// recordings; `PolkaPieceMaterials`): which of the piece's originals the menu lists, what the notes and a recording
/// are called, and the notes or one recording on the screen; and what a recording over the notes does to them
/// (`PolkaPieceSession.coverNotes`).
@MainActor
final class PolkaPieceMaterialsTests: XCTestCase {
    private func original(_ id: String, kind: String = "audio", state: String = "here", hidden: Bool = false) -> SourceLayers.Original {
        SourceLayers.Original(id: id, kind: kind, shown: "Take \(id)", fileName: "\(id).m4a", state: state, removedAt: nil, kept: "device",
                              pages: nil, durationMs: 161_000, hidden: hidden, notes: [], pageMarks: 0)
    }

    private func layers(_ originals: [SourceLayers.Original], from operation: String = "import") -> SourceLayers {
        var layers = SourceLayers()
        layers.working = "notes_1"
        layers.notes = [SourceLayers.Notes(id: "notes_1", role: "working", name: nil, op: operation, engine: nil, at: nil, original: nil,
                                           state: nil, edits: 0, taken: 0, hidden: false)]
        layers.originals = originals
        return layers
    }

    private func materials() -> PolkaPieceMaterials {
        PolkaPieceMaterials(piece: OpenPiece(id: 9_000_010, title: "Both", pages: [], timemap: ""))
    }

    func off_testTheButtonIsOfferedOnlyWhenThePieceHasARecordingToShow() {
        let materials = materials()
        XCTAssertFalse(materials.offered, "nothing read yet")
        materials.take(layers([original("pdf", kind: "pdf"), original("gone", state: "removed"), original("put-away", hidden: true)]))
        XCTAssertFalse(materials.offered, "a PDF, a removed recording and a hidden one are not shown")
        materials.take(layers([original("a"), original("pdf", kind: "pdf")]))
        XCTAssertTrue(materials.offered)
        XCTAssertEqual(materials.recordings.map(\.id), ["a"])
    }

    func off_testTheNotesAreNamedByHowTheyCameAndARecordingByItsNameAmongSeveral() {
        let materials = materials()
        let text = materials.text
        XCTAssertEqual(materials.notesName, text["polkaPiece.materials.notes"], "not read yet")
        materials.take(layers([original("a")], from: "import"))
        XCTAssertEqual(materials.notesName, text["polkaPiece.materials.notes.file"])
        XCTAssertEqual(materials.shownName, materials.notesName, "the notes are on the screen")
        XCTAssertEqual(materials.name(of: materials.recordings[0]), text["polkaRecording.badge"], "the piece's one recording")
        materials.take(layers([original("a"), original("b")], from: "pdfRecognition"))
        XCTAssertEqual(materials.notesName, text["polkaPiece.materials.notes.scan"])
        XCTAssertEqual(materials.name(of: materials.recordings[1]), text.format("polkaPiece.materials.recording.named", "Take b"))
        materials.take(layers([original("a")], from: "audioRecognition"))
        XCTAssertEqual(materials.notesName, text["polkaPiece.materials.notes.recording"])
    }

    func off_testARecordingChosenIsShownAndTheNotesComeBack() {
        let materials = materials()
        let away = original("away", state: "onAnotherDevice")
        materials.take(layers([original("a"), away]))
        XCTAssertNil(materials.shown)
        materials.show(recording: "nobody")
        XCTAssertNil(materials.shown, "only a recording of the piece")
        materials.show(recording: "a")
        XCTAssertEqual(materials.shown, "a")
        XCTAssertEqual(materials.shownName, materials.text.format("polkaPiece.materials.recording.named", "Take a"))
        materials.show(recording: "away")
        XCTAssertEqual(materials.shown, "away", "one whose sound is elsewhere opens too: its screen says so")
        materials.showNotes()
        XCTAssertNil(materials.shown)
        XCTAssertEqual(materials.detail(of: materials.recordings[0]), SourceLayers.caption(of: materials.recordings[0], materials.text))
        XCTAssertTrue(materials.detail(of: away).hasSuffix(materials.text["polkaRecording.missing.short"]))
    }

    /// E-recscreen-24: a recording shown over the notes stops their sound, one sound at a time, and covers their page
    /// (`ScoreController.covered`); the notes shown again are uncovered, and nothing sounds by itself.
    func off_testARecordingOverTheNotesStopsTheirSoundAndCoversTheirPage() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        let session = PolkaPieceSession(piece: piece)
        defer {
            session.player.shutdown()
            _ = MusicCore.close(piece: piece.id)
        }
        await session.player.load(piece: piece.id)
        XCTAssertTrue(session.player.ready, "the notes' sound loaded")
        session.play()
        await until { session.player.state == .playing }
        XCTAssertEqual(session.player.state, .playing)

        session.coverNotes(true)
        await until { session.player.state == .stopped }
        XCTAssertEqual(session.player.state, .stopped, "one sound at a time")
        XCTAssertTrue(session.score.covered)

        session.coverNotes(false)
        XCTAssertFalse(session.score.covered)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(session.player.state, .stopped, "back on the notes nothing sounds by itself")
    }
}
