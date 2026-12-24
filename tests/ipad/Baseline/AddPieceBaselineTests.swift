import UIKit
import UniformTypeIdentifiers
import XCTest

@testable import MotiffLab

/// Adding a piece and a piece that is only its recording, as Andrei approved them for 1.1 (docs/ux-baseline.md, ADD-01,
/// ADD-02, VIEW-08, VIEW-09 and VIEW-10; his finding 29 and answers 2–4 to the plan of 1.1, 2026-11-19 21:51 UTC): pages
/// and recordings added on Add piece, a recording's waveform view, «Распознать · Pro» on it and its notes under it, and
/// Sources on a PDF with no notes yet. Taken through what Add piece, the library and the Sources sheet call, over the real
/// music-core, in Russian; the screens' look, the sound heard and the scan server are the device's.
@MainActor
final class AddPieceBaselineTests: XCTestCase {
    /// The pieces opened in music-core for a test, and what it left on the device.
    private var opened: [Int32] = []
    private var made: [URL] = []
    private let russian = UIText(language: "ru")

    /// Four quarter notes, C D E F, at 120 a minute: what the scan server answers for two seconds of a recording (also
    /// RecordingFrameBaselineTests' recording that matches nothing of Für Elise).
    static let heardMidi = "TVRoZAAAAAYAAAABAeBNVHJrAAAALwD/UQMHoSAAkDxQg2CAPAAAkD5Qg2CAPgAAkEBQg2CAQAAAkEFQg2CAQQAA/y8A"

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
        for file in made { try? FileManager.default.removeItem(at: file) }
        made = []
    }

    /// A file the player picks in Files, under its own name.
    private func onDisk(_ name: String, _ data: Data) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("add-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        made.append(folder)
        let file = folder.appendingPathComponent(name)
        try data.write(to: file)
        return file
    }

    /// A PDF of empty A4 pages.
    private func pages(_ count: Int) -> Data {
        UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { context in
            for _ in 0..<count { context.beginPage() }
        }
    }

    /// A white picture, as a photo of a page.
    private func picture() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 60, height: 80)).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 60, height: 80))
        }
    }

    /// Two seconds of a tone picked on Add piece → «Из записи», made a piece as the card makes it, and what the library
    /// reads of it; its project file and its sound kept on this iPad go after the test.
    private func recordingPiece(_ name: String) async throws -> (project: URL, summary: PieceSummary) {
        let tone = (0..<44_100).map { Int16(6_000 * sin(Double($0) * 2 * .pi * 330 / RecordingSound.sampleRate)) }
        let picked = try onDisk(name, RecordingSound.wav(tone[...]))
        let project = try await RecordingPiece.make(picked, language: "ru").get()
        made.append(project)
        let read = await PieceSummary.read(project)
        let summary = try XCTUnwrap(read, "the library reads the new piece")
        if let id = summary.id { made.append(OriginalSounds.folder(project: id)) }
        return (project, summary)
    }

    /// The piece of a project file opened as the library opens it, closed when the test ends.
    private func reopened(_ project: URL) async throws -> OpenPiece {
        let piece = try await OpenPiece.open(fileName: project.lastPathComponent, data: Data(contentsOf: project), language: "ru").get()
        opened.append(piece.id)
        return piece
    }

    /// VIEW-08: a piece that is only its recording shows the recording's waveform, read on this iPad, with the play cursor
    /// where the sound is; a tap across it puts the sound at the moment under it, within the recording, and starts
    /// nothing. Its Contents say they come with the notes.
    func off_testVIEW08ARecordingPieceIsItsWaveformAndATapPutsTheSoundThere() async throws {
        let (project, _) = try await recordingPiece("Ноктюрн.wav")
        let piece = try await reopened(project)
        let projectId = try XCTUnwrap(piece.own?.id)
        let recording = try XCTUnwrap(piece.recording)
        let sound = try XCTUnwrap(OriginalSounds.file(project: projectId, original: recording), "the sound the screen plays")
        let read = await RecordingWave.read(sound)
        let wave = try XCTUnwrap(read, "the waveform is read on this iPad")
        XCTAssertEqual(wave.levels.count, 20, "how loud it is every 100 ms of its two seconds")
        XCTAssertEqual(wave.columns(40).count, 40, "drawn in columns across the screen")

        // The recording's screen since 2.0: its player, and the wave in rows of a landscape screen's width (B-145).
        let player = RecordingPlayer()
        defer { player.shutdown() }
        await player.load(sound)
        let (ready, length) = (player.ready, player.length)
        XCTAssertTrue(ready, "the sound the screen plays is loaded")
        XCTAssertEqual(length, 2000)
        let rows = RecordingWaveRows(length: length, width: 1130, secondWidth: PolkaMeasure.waveSecondWidth)
        let start = rows.x(of: player.heard, in: 0)
        XCTAssertEqual(start, 0, "the cursor at the start")
        let quarter = rows.x(of: length, in: 0) / 4
        player.apply(.place(Double(rows.moment(at: quarter, in: 0))))
        let (at, state) = (player.heard, player.state)
        XCTAssertEqual(at, 500, "a tap a quarter along the wave puts the sound a quarter in")
        XCTAssertEqual(rows.x(of: at, in: 0), quarter, accuracy: 0.01, "and the cursor there")
        XCTAssertEqual(state, .stopped, "the tap only moves it")
        player.apply(.place(Double(rows.moment(at: rows.width, in: 0))))
        let beyond = player.heard
        XCTAssertEqual(beyond, 2000, "a tap past the wave's end: kept within the recording")
        player.apply(.place(9_000))
        let kept = player.heard
        XCTAssertEqual(kept, 2000, "the sound itself never goes past the end")
    }

    /// ADD-03 (v1.5 r-2b, the lead's a-2/2): a piece added is saved under the work's title as the library shows it, with a
    /// number when that name is taken, so the same file opened twice is a second piece; a character a file name cannot hold
    /// is a space, and a title with none it can hold is «Piece». Taken through the name the library gives a new project
    /// file; Files' look is the device's.
    func off_testADD03APieceIsSavedUnderTheWorksTitleNumberedWhenTaken() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("add-baseline-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        made.append(folder)
        let first = ProjectFiles.newURL(for: "Für Elise", in: folder)
        XCTAssertEqual(first.lastPathComponent, "Für Elise.motiff.json", "named by the work's title")
        try Data("{}".utf8).write(to: first)
        XCTAssertEqual(ProjectFiles.newURL(for: "Für Elise", in: folder).lastPathComponent, "Für Elise 2.motiff.json", "taken: a second piece, numbered")
        XCTAssertEqual(ProjectFiles.fileName(for: "Прелюдия: до мажор"), "Прелюдия  до мажор")
        XCTAssertEqual(ProjectFiles.fileName(for: "???"), "Piece")
    }
}
