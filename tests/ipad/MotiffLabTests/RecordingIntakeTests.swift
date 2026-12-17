import XCTest
@testable import MotiffLab

/// A recording that comes from outside (2.0 stage 2; brief 4.1.13, 4.13.2, 6.5; canvas B-149, B-150;
/// `RecordingIntake`): what a file is, a protected track refused before anything is made of it, a copy iPadOS made
/// for the app removed once done with and the musician's own file never, and the sound brought back for a recording
/// that has none here kept as that recording's, not as a second one.
@MainActor
final class RecordingIntakeTests: XCTestCase {
    func testAFileIsASoundOrAVideoByItsExtension() {
        for name in ["a.mp3", "a.M4A", "a.wav", "a.aiff", "a.flac", "a.m4p"] {
            XCTAssertEqual(RecordingIntake.kind(of: URL(fileURLWithPath: "/tmp/\(name)")), .sound, name)
        }
        for name in ["a.mp4", "a.MOV", "a.m4v"] {
            XCTAssertEqual(RecordingIntake.kind(of: URL(fileURLWithPath: "/tmp/\(name)")), .video, name)
        }
        XCTAssertNil(RecordingIntake.kind(of: URL(fileURLWithPath: "/tmp/a.pdf")))
        XCTAssertNil(RecordingIntake.kind(of: URL(fileURLWithPath: "/tmp/no-extension")))
    }

    func testAProtectedTrackIsRefusedAndAToneIsTakenWithItsLength() async throws {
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

    func testOnlyACopyIPadOSMadeIsRemovedOnceDoneWith() throws {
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

    func testTheSoundBroughtBackIsKeptAsThatRecordingsSound() async throws {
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

    func testFreeSpaceIsAskedOfTheIPad() {
        XCTAssertFalse(RecordingIntake.lacksSpace(for: 1))
        XCTAssertTrue(RecordingIntake.lacksSpace(for: .max))
    }
}
