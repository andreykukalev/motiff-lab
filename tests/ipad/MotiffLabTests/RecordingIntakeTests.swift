import XCTest
@testable import MotiffLab

/// A recording that comes from outside (2.0 stage 2; brief 4.1.13, 4.13.2, 6.5; canvas B-149, B-150;
/// `RecordingIntake`): what a file is, a protected track refused before anything is made of it, a copy iPadOS made
/// for the app removed once done with and the musician's own file never, and the sound brought back for a recording
/// that has none here kept as that recording's, not as a second one.
@MainActor
final class RecordingIntakeTests: XCTestCase {
    func off_testAFileIsASoundOrAVideoByItsExtension() {
        for name in ["a.mp3", "a.M4A", "a.wav", "a.aiff", "a.flac", "a.m4p"] {
            XCTAssertEqual(RecordingIntake.kind(of: URL(fileURLWithPath: "/tmp/\(name)")), .sound, name)
        }
        for name in ["a.mp4", "a.MOV", "a.m4v"] {
            XCTAssertEqual(RecordingIntake.kind(of: URL(fileURLWithPath: "/tmp/\(name)")), .video, name)
        }
        XCTAssertNil(RecordingIntake.kind(of: URL(fileURLWithPath: "/tmp/a.pdf")))
        XCTAssertNil(RecordingIntake.kind(of: URL(fileURLWithPath: "/tmp/no-extension")))
    }

    func off_testAProtectedTrackIsRefusedAndAToneIsTakenWithItsLength() async throws {
        let tone = try intakeTone(1_500)
        let taken = await RecordingIntake.check(tone)
        XCTAssertEqual(taken, .success(1_500))
        let unprotected = await RecordingIntake.isProtected(tone)
        XCTAssertFalse(unprotected)

        // A bought track's file: protected whatever is in it, and nothing of it is read.
        let bought = try intakeTone(named: "Autumn-live.m4p")
        let refused = await RecordingIntake.check(bought)
        XCTAssertEqual(refused, .failure(.protected))

        let noSound = tone.deletingLastPathComponent().appendingPathComponent("Words.mp3")
        try Data("not a sound".utf8).write(to: noSound)
        let unread = await RecordingIntake.check(noSound)
        XCTAssertEqual(unread, .failure(.unreadable))
        XCTAssertTrue(FileManager.default.fileExists(atPath: bought.path), "a check writes and removes nothing")
    }

    func off_testOnlyACopyIPadOSMadeIsRemovedOnceDoneWith() throws {
        let documents = FileManager.default.temporaryDirectory.appendingPathComponent("documents-\(UUID().uuidString)", isDirectory: true)
        let inbox = documents.appendingPathComponent("Inbox", isDirectory: true)
        let shared = try intakeTone(named: "Shared.wav", in: inbox)
        let own = try intakeTone(named: "Own.wav", in: documents)
        addTeardownBlock { try? FileManager.default.removeItem(at: documents) }

        XCTAssertTrue(RecordingIntake.isInboxCopy(shared, documents: documents))
        XCTAssertFalse(RecordingIntake.isInboxCopy(own, documents: documents))
        RecordingIntake.finished(with: own, documents: documents)
        XCTAssertTrue(FileManager.default.fileExists(atPath: own.path), "the musician's own file stays")
        RecordingIntake.finished(with: shared, documents: documents)
        XCTAssertFalse(FileManager.default.fileExists(atPath: shared.path), "nothing is left in the app's Inbox")
    }

    func off_testTheSoundBroughtBackIsKeptAsThatRecordingsSound() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("sounds-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        XCTAssertNil(OriginalSounds.file(project: "project_1", original: "original_1", in: root))

        let bought = try intakeTone(named: "Bought.m4p")
        let refused = await RecordingIntake.restore(bought, project: "project_1", original: "original_1", in: root)
        XCTAssertEqual(refused, .protected)
        XCTAssertNil(OriginalSounds.file(project: "project_1", original: "original_1", in: root), "nothing half-kept")

        let tone = try intakeTone()
        let kept = await RecordingIntake.restore(tone, project: "project_1", original: "original_1", in: root)
        XCTAssertNil(kept)
        let file = try XCTUnwrap(OriginalSounds.file(project: "project_1", original: "original_1", in: root))
        XCTAssertEqual(file.pathExtension, "wav")
        let files = try FileManager.default.contentsOfDirectory(atPath: OriginalSounds.folder(project: "project_1", in: root).path)
        XCTAssertEqual(files.count, 1, "the one recording's one sound: no second original")
    }

    /// The kit's Für Elise open in music-core, closed after the test with the sounds kept for it.
    private func examplePiece() async throws -> (piece: OpenPiece, project: String) {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        let project = try XCTUnwrap(piece.own?.id)
        addTeardownBlock {
            _ = await MusicCore.run { MusicCore.close(piece: piece.id) }
            try? FileManager.default.removeItem(at: OriginalSounds.folder(project: project))
        }
        return (piece, project)
    }

    func off_testARecordingIsAddedAsAnOriginalWhoseSoundIsKeptAndOneNotKeptLeavesNone() async throws {
        let (piece, project) = try await examplePiece()
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("sounds-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }

        let added = try await OriginalSounds.add(try intakeTone(), to: piece.id, project: project, now: SourcesController.now(), in: root).get()
        XCTAssertNotNil(OriginalSounds.file(project: project, original: added.id, in: root), "its sound is kept on this iPad")
        let answered = try XCTUnwrap(SourceLayers(answer: added.answer), "music-core's answer is the piece's sources")
        XCTAssertEqual(answered.original(added.id)?.kept, "device")

        // A sound that cannot be kept (no folder can be made where the sounds go): the original is taken out again.
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let blocked = root.appendingPathComponent("not-a-folder")
        try Data("a file".utf8).write(to: blocked)
        let other = try intakeTone(2_000, named: "Other.wav")
        guard case .failure(.notKept) = await OriginalSounds.add(other, to: piece.id, project: project, now: SourcesController.now(), in: blocked) else {
            return XCTFail("a sound not kept is said")
        }
        let read = await PieceCore(piece: piece.id).sourceLayers(OriginalSounds.request(project: project)).value.map(SourceLayers.init)
        let layers = try XCTUnwrap(read)
        XCTAssertEqual(layers.originals.filter { $0.isRecording && !$0.isRemoved }.map(\.id), [added.id], "no original without its sound")
    }

    func off_testARecordingAddedWhosePiecesFileIsNotWrittenIsStillInThePiece() async throws {
        let opened = try await examplePiece()
        var piece = opened.piece
        piece.file = FileManager.default.temporaryDirectory.appendingPathComponent("no-such-\(UUID().uuidString)/piece.motiff.json")
        let added = try await RecordingIntake.add(try intakeTone(), to: piece, now: SourcesController.now()).get()
        XCTAssertFalse(added.saved, "the file was not written")
        XCTAssertNotNil(OriginalSounds.file(project: opened.project, original: added.original), "the recording is in the open piece with its sound")
    }

    func off_testFreeSpaceIsAskedOfTheIPad() {
        XCTAssertFalse(RecordingIntake.lacksSpace(for: 1))
        XCTAssertTrue(RecordingIntake.lacksSpace(for: .max))
    }
}
