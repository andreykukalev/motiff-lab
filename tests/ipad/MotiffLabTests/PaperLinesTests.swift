import XCTest
@testable import MotiffLab

/// A piece whose notes 1.27 read from its PDF, with none of the paper's lines.
enum EarlierReading {
    private static func fixture(_ name: String) throws -> Data {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("backend/Unit/MotiffLab.MusicCore.Tests/Import/Vector/Fixtures/\(name)")
        return try Data(contentsOf: url)
    }

    /// Its project file: Für Elise as its PDF gives it, or beside another `pdf`; `largerNotes` its step of «Размер нот».
    @MainActor
    static func file(pdf: String = "fur-elise-a4.pdf", largerNotes: Int = 0) async throws -> Data {
        let own = try await OpenPiece.open(fileName: "own.pdf", data: fixture("fur-elise-a4.pdf"), language: "en").get()
        defer { MusicCore.close(piece: own.id) }
        let reader = PdfReader()
        let opened = await reader.open(own.id)
        XCTAssertTrue(opened)
        while reader.pages.next != nil { guard await reader.readNext() else { break } }
        let read = await reader.notes()
        reader.close()
        let notes = try XCTUnwrap(Data(base64Encoded: XCTUnwrap(read?["musicXml"] as? String)))
        let bare = ["<print[^>]*/>", "<print[^>/]*>[\\s\\S]*?</print>"].reduce(String(decoding: notes, as: UTF8.self)) {
            $0.replacingOccurrences(of: $1, with: "", options: .regularExpression)
        }
        let piece = try await OpenPiece.open(fileName: "printed.pdf", data: fixture(pdf), language: "en").get()
        defer { MusicCore.close(piece: piece.id) }
        _ = MusicCore.call(piece: piece.id, "document.read", facadeRequest([
            "musicXml": Data(bare.utf8).base64EncodedString(), "engine": "vector 1", "pages": 3, "now": "2026-12-20T10:00:00Z",
        ]))
        var file = try XCTUnwrap(facadeObject(MusicCore.call(piece: piece.id, "project.save", nil)))
        try saved(&file, largerNotes: largerNotes)
        return try JSONSerialization.data(withJSONObject: file)
    }

    /// The project file of a piece without phrases as 1.27 saved it (version 26): none of the notes' lines, the size of the
    /// notes in the workspace, the phrases by where each ends, and the tempo left in whole percents.
    static func saved(_ file: inout [String: Any], largerNotes: Int) throws {
        file["version"] = 26
        file["minReader"] = 25
        var workspace = try XCTUnwrap(file["workspace"] as? [String: Any])
        if largerNotes > 0 { workspace["largerNotes"] = largerNotes }
        workspace["phrases"] = ["ends": [Int](), "cuts": [Int](), "names": [Any](), "partNames": [Any]()] as [String: Any]
        var points = try XCTUnwrap(workspace["resumePoints"] as? [[String: Any]])
        for at in points.indices {
            let share = try XCTUnwrap(points[at].removeValue(forKey: "tempoShare") as? Double)
            points[at]["tempoPercent"] = Int((share * 100).rounded())
        }
        workspace["resumePoints"] = points
        file["workspace"] = workspace
        var entries = try XCTUnwrap(file["notes"] as? [[String: Any]])
        entries[0]["layout"] = nil
        file["notes"] = entries
    }
}

/// «Как в PDF» for a piece an earlier version read (#1349): its PDF is read again on the iPad for the lines alone, and what
/// could not be read is said.
@MainActor
final class PaperLinesTests: FacadeFixturesCase {
    private let lines = PieceLinesModel()

    /// The piece open and its lines read, as «Ещё» does.
    private func opened(_ file: Data) async throws -> OpenPiece {
        let piece = try await OpenPiece.open(fileName: "again.motiff.json", data: file, language: "en").get()
        await lines.read(piece)
        XCTAssertEqual(lines.answer?.source, .toRead)
        XCTAssertEqual(lines.chosen, .now)
        return piece
    }

    func testThePdfsLinesAreReadAsTheyAreChosenAndTheFormerComeBack() async throws {
        let piece = try await opened(EarlierReading.file())
        defer { MusicCore.close(piece: piece.id) }
        let before = try XCTUnwrap(lines.answer?.starts)
        let edits = PieceEdits.shared.count(of: piece.id)

        XCTAssertTrue(lines.ask(.source))
        XCTAssertEqual(lines.chosen, .source, "the list shows the choice at once")
        XCTAssertFalse(lines.ask(.source), "asked already")
        let read = await lines.paperIsRead(on: piece.id)
        XCTAssertEqual(read, true)
        XCTAssertEqual(lines.answer?.choice, .now, "nothing is chosen by reading")
        let chosen = await lines.choose(.source, on: piece.id)
        XCTAssertTrue(chosen)

        XCTAssertNil(lines.asked)
        XCTAssertEqual(lines.answer?.starts.count, 19, "the paper's lines")
        XCTAssertEqual(lines.answer?.pages, [0, 32, 72])
        XCTAssertEqual(PieceEdits.shared.count(of: piece.id), edits + 2, "both are written into the file")
        XCTAssertTrue(lines.ask(.now))
        let back = await lines.choose(.now, on: piece.id)
        XCTAssertTrue(back)
        XCTAssertEqual(lines.answer?.starts, before)
    }

    func testAnotherChoiceMeanwhileWins() async throws {
        let piece = try await opened(EarlierReading.file())
        defer { MusicCore.close(piece: piece.id) }
        XCTAssertTrue(lines.ask(.source))
        let reading = Task { await lines.paperIsRead(on: piece.id) }
        await Task.yield()
        XCTAssertTrue(lines.ask(.usual))
        let read = await reading.value
        XCTAssertNil(read)
        XCTAssertEqual(lines.chosen, .usual)
        XCTAssertEqual(lines.answer?.source, .toRead, "nothing was learnt of the PDF, so it can be asked again")
    }

    /// The piece left while its PDF is read: nothing is written into its file, which the library may change by then.
    func testAPieceLeftMeanwhileIsNotWritten() async throws {
        let piece = try await opened(EarlierReading.file())
        defer { MusicCore.close(piece: piece.id) }
        let edits = PieceEdits.shared.count(of: piece.id)
        XCTAssertTrue(lines.ask(.source))
        let reading = Task { await lines.paperIsRead(on: piece.id) }
        await Task.yield()
        lines.leave()
        let read = await reading.value
        XCTAssertNil(read)
        XCTAssertEqual(PieceEdits.shared.count(of: piece.id), edits)
        XCTAssertEqual(lines.chosen, .now)
    }

    /// A PDF of other music than the notes: the piece stays as it was, the choice is pale and the piece's details say why.
    func testAPdfWhoseLinesDoNotFitIsTold() async throws {
        let piece = try await opened(EarlierReading.file(pdf: "promenade-a4.pdf"))
        defer { MusicCore.close(piece: piece.id) }
        XCTAssertTrue(lines.ask(.source))
        let read = await lines.paperIsRead(on: piece.id)
        XCTAssertEqual(read, false)
        XCTAssertEqual(lines.chosen, .now)
        let answer = try XCTUnwrap(lines.answer)
        let text = UIText(language: "ru")
        XCTAssertEqual(PolkaLinesChoice.options(answer, numbers: [], text: text).map(\.unavailable), [nil, "строки PDF не прочитались", nil])
        XCTAssertEqual(PolkaLibraryLinesUnread.title(answer, text: text), "Строки PDF не прочитались")

        let file = FileManager.default.temporaryDirectory.appendingPathComponent("paper-\(UUID().uuidString).motiff.json")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data(MusicCore.call(piece: piece.id, "project.save", nil).utf8).write(to: file)
        let kept = await LinesAnswer.read(file, open: nil)
        XCTAssertEqual(kept?.source, .unread, "the details of a piece not open read them from its file")
    }

    func testNotesFromNoPaperSayNothingOfLines() {
        let answer = LinesAnswer(choice: .usual, spacing: nil, starts: [], pages: [], settled: false, now: false)
        XCTAssertNil(PolkaLibraryLinesUnread.title(answer, text: UIText(language: "ru")))
    }
}
