import XCTest
@testable import MotiffLab

/// What the tests of the recording's screen share (PolkaRecordingSessionTests, PolkaRecordingBookmarksTests): a piece that
/// is only a recording, made from a tone as «Добавить пьесу» makes one, its file opened as the library opens it, and
/// a session on it whose sound is ready.
@MainActor
class RecordingSessionTestCase: XCTestCase {
    /// What this iPad keeps for the test's sessions (the place stopped at, «Цикл»), none of another test's.
    private(set) lazy var defaults: UserDefaults = {
        let suite = "recording-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suite) }
        return UserDefaults(suiteName: suite) ?? .standard
    }()

    /// A piece that is only a recording of `seconds` of a tone, opened, with its project file as the library gives it;
    /// its files and its sound go after the test.
    func piece(seconds: Int = 4) async throws -> OpenPiece {
        let samples = (0..<Int(RecordingSound.sampleRate) * seconds).map { Int16(6_000 * sin(Double($0) * 2 * .pi * 330 / RecordingSound.sampleRate)) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("session-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let picked = folder.appendingPathComponent("By ear.wav")
        try RecordingSound.wav(samples[...]).write(to: picked)
        let project = try await RecordingPiece.make(picked, language: "en").get()
        var opened = try await reopened(project)
        opened.file = project
        let sounds = opened.own?.id.map { OriginalSounds.folder(project: $0) }
        addTeardownBlock {
            try? FileManager.default.removeItem(at: folder)
            try? FileManager.default.removeItem(at: project)
            if let sounds { try? FileManager.default.removeItem(at: sounds) }
        }
        return opened
    }

    /// The project file opened as the library opens it, under a number of its own, closed after the test.
    func reopened(_ project: URL) async throws -> OpenPiece {
        let opened = try await OpenPiece.open(fileName: project.lastPathComponent, data: Data(contentsOf: project), language: "en").get()
        addTeardownBlock { _ = await MusicCore.run { MusicCore.close(piece: opened.id) } }
        return opened
    }

    /// A session whose sound is ready; the test shuts it.
    func ready(seconds: Int = 4) async throws -> PolkaRecordingSession {
        try await ready(piece(seconds: seconds))
    }

    func ready(_ piece: OpenPiece, original: String? = nil, defaults: UserDefaults? = nil) async throws -> PolkaRecordingSession {
        let session = PolkaRecordingSession(piece: piece, original: original, defaults: defaults ?? self.defaults)
        await session.appeared()
        XCTAssertEqual(session.sound, .ready)
        return session
    }
}
