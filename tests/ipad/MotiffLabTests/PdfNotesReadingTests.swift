import PDFKit
import XCTest
@testable import MotiffLab

/// The notes of a PDF read on the iPad (canvas PD-15 to PD-17, PD-19; #1133): what the pages read tell, the reading on the
/// piece's screen and after it was left, stopped and refused, and what is told of the notes that came. The PDFs are the
/// vector reader's own fixtures, in the public domain.
@MainActor
final class PdfNotesReadingTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("library-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "PdfNotesReadingTests"))
        defaults.removePersistentDomain(forName: "PdfNotesReadingTests")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: "PdfNotesReadingTests")
    }

    // MARK: - The pages read

    private func answer(_ page: Int, of count: Int, _ kind: String, reason: String? = nil) -> String {
        var object: [String: Any] = ["engine": "vector 2", "pages": count, "page": page, "kind": kind]
        object["reason"] = reason
        if kind == "read" {
            object["musicxml"] = "<page \(page)>"
            object["report"] = ["engine": "vector 2"]
        }
        return facadeRequest(object)
    }

    func testThePagesReadTellTheNextTheUnreadAndWhatTheNotesAreAskedWith() throws {
        var pages = PdfPagesRead()
        XCTAssertEqual(pages.next, 1)
        XCTAssertFalse(pages.take(#"{"error": "badRequest"}"#))
        XCTAssertEqual(pages.next, 1, "nothing was read")
        XCTAssertTrue(pages.take(answer(1, of: 3, "blank")))
        XCTAssertEqual([pages.count, pages.next], [3, 2])
        XCTAssertFalse(pages.isScan, "a title page is no picture of music")
        XCTAssertTrue(pages.take(answer(2, of: 3, "scan", reason: "image")))
        XCTAssertTrue(pages.isScan)
        XCTAssertTrue(pages.take(answer(3, of: 3, "read")))
        XCTAssertNil(pages.next)
        XCTAssertFalse(pages.isScan)
        XCTAssertEqual([pages.blank, pages.unread, pages.read], [[1], [2], [3]])

        let request = pages.request(score: "<score/>", language: "en", now: Date())
        XCTAssertEqual(request["musicXml"] as? String, Data("<score/>".utf8).base64EncodedString())
        XCTAssertEqual(request["engine"] as? String, "vector 2")
        XCTAssertEqual(request["pages"] as? Int, 3)
        XCTAssertEqual(["blank", "unread", "read"].map { request[$0] as? [Int] }, [[1], [2], [3]])
        XCTAssertEqual((request["reports"] as? [String])?.count, 1, "one for each page of the notes")
    }

    func testPagesDrawnInAWayTheReaderDoesNotKnowAreNoScan() {
        var pages = PdfPagesRead()
        XCTAssertTrue(pages.take(answer(1, of: 2, "scan", reason: "image")))
        XCTAssertTrue(pages.take(answer(2, of: 2, "scan", reason: "font")))
        XCTAssertEqual(pages.unread, [1, 2])
        XCTAssertFalse(pages.isScan)
    }

    // MARK: - The reading

    /// The PDF added to a library and on its screen, and the reading of its notes.
    private func opened(_ pdf: Data, _ name: String) async throws -> (library: LibraryModel, readings: PdfNotesReadings, reading: PdfNotesReading, piece: OpenPiece) {
        let folder = folder!, picked = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(name)")
        try pdf.write(to: picked)
        addTeardownBlock { try? FileManager.default.removeItem(at: picked) }
        let library = LibraryModel(language: "en", folder: { folder }, defaults: defaults)
        await library.open(.success(picked))
        let piece = try XCTUnwrap(library.piece)
        addTeardownBlock { @MainActor in
            for id in Set([piece.id, library.piece?.id ?? piece.id]) { _ = await MusicCore.run { MusicCore.close(piece: id) } }
        }
        XCTAssertTrue(piece.isDocument)
        let readings = PdfNotesReadings(library: library)
        let reading = try XCTUnwrap(readings.reading(of: piece))
        XCTAssertTrue(readings.reading(of: piece) === reading, "one for the piece, however often its screen is made")
        reading.opened(piece.id)
        return (library, readings, reading, piece)
    }

    private func furElise() throws -> Data {
        try Data(contentsOf: ScanSupport.promenade.deletingLastPathComponent().appendingPathComponent("fur-elise-a4.pdf"))
    }

    private func offered(_ reading: PdfNotesReading) async throws {
        reading.look()
        XCTAssertEqual(reading.step, .looking)
        try await ScanSupport.wait("the notes can be read") { reading.step == .offered }
    }

    /// PD-15 to PD-17: looked, read, in the piece's file with its PDF, and shown once in place of the PDF alone.
    func testTheNotesComeIntoThePieceOnTheScreen() async throws {
        let (library, readings, reading, piece) = try await opened(furElise(), "Elise.pdf")
        let file = try XCTUnwrap(piece.file)
        XCTAssertTrue(reading.mayAsk)
        try await offered(reading)
        XCTAssertEqual([reading.page, reading.count], [1, 3], "looked no further than the first page read")
        XCTAssertNil(readings.landing(of: piece))

        reading.start()
        XCTAssertFalse(reading.mayAsk)
        try await ScanSupport.wait("the notes read", seconds: 60) { reading.step == .ready }
        XCTAssertEqual(reading.page, 3)
        let kept = await PieceSummary.read(file)
        XCTAssertEqual([kept?.hasNotes, kept?.document], [true, true])
        XCTAssertEqual(kept?.documentPages.count, 3)
        XCTAssertEqual(readings.landing(of: piece), .notesOfPdf(shown: false))

        // The PDF's screen writes the file as it goes: the notes are in its piece too.
        try await ProjectFiles.save(piece: piece.id, to: file)
        let saved = await PieceSummary.read(file)
        XCTAssertEqual(saved?.hasNotes, true)

        readings.show(reading, onNotes: true)
        try await ScanSupport.wait("the piece with its notes") { library.piece?.isDocument == false }
        let whole = try XCTUnwrap(library.piece)
        XCTAssertFalse(whole.pages.isEmpty)
        XCTAssertEqual(readings.landing(of: whole), .notesOfPdf(shown: true))
        readings.landed(whole.file)
        XCTAssertNil(readings.landing(of: whole), "told once")
    }

    func testThePieceLeftWhileItIsReadGetsItsNotesInItsFile() async throws {
        let (library, readings, reading, piece) = try await opened(furElise(), "Elise.pdf")
        try await offered(reading)
        reading.start()
        library.piece = nil
        reading.left(piece.id)
        try await ScanSupport.wait("the notes read", seconds: 60) { reading.step == .ready }
        let kept = try await PieceSummary.read(XCTUnwrap(piece.file))
        XCTAssertEqual([kept?.hasNotes, kept?.document], [true, true])
        XCTAssertEqual(readings.landing(of: piece), .notesOfPdf(shown: false), "opened next, it is told there")
    }

    /// The piece deleted while its notes are read stays deleted.
    func testAPieceDeletedWhileItIsReadIsNotWrittenAgain() async throws {
        let (library, _, reading, piece) = try await opened(furElise(), "Elise.pdf")
        let file = try XCTUnwrap(piece.file)
        try await offered(reading)
        reading.start()
        library.piece = nil
        reading.left(piece.id)
        try FileManager.default.removeItem(at: file)
        try await ScanSupport.wait("the reading over", seconds: 60) { reading.step == .failed }
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testAReadingStoppedOrNotBegunLeavesThePdfAsItWas() async throws {
        let (_, readings, reading, piece) = try await opened(furElise(), "Elise.pdf")
        try await offered(reading)
        reading.start()
        reading.stop()
        XCTAssertEqual(reading.step, .none)
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(reading.step, .none, "what was being read has no effect")
        let kept = try await PieceSummary.read(XCTUnwrap(piece.file))
        XCTAssertEqual(kept?.hasNotes, false)
        XCTAssertNil(readings.landing(of: piece))

        try await offered(reading)
        reading.left(piece.id)
        XCTAssertEqual(reading.step, .none, "«Прочитать ноты» was not pressed")
        reading.look()
        XCTAssertEqual(reading.step, .none, "there is no piece on the screen to look at")
    }

    /// PD-19.
    func testAPdfOfPhotosIsRefusedAsAScan() async throws {
        let (_, _, reading, _) = try await opened(ScanSupport.scannedPdf(pages: 2), "Photos.pdf")
        reading.look()
        try await ScanSupport.wait("looked through") { reading.step != .looking }
        XCTAssertEqual(reading.step, .refused(scan: true))
        XCTAssertTrue(reading.mayAsk, "asked again, it says so again")
        reading.start()
        XCTAssertEqual(reading.step, .refused(scan: true))
    }

    // MARK: - What is told

    func testTheNotesThatCameAreToldWithWhatIsDoubtfulAndUnread() {
        let text = UIText.of("ru")
        func told(doubtful: Int = 0, unread: [Int] = [], offer: Bool = true) -> PolkaSessionNotice {
            var check = CheckShelf()
            check.doubtful = (0..<doubtful).map { CheckShelf.DoubtfulBar(bar: $0 + 1, span: 0..<1) }
            check.unreadPages = unread
            return PolkaPieceLands.ready(check, offer: offer, text)
        }
        XCTAssertEqual(told().text, "Ноты готовы.")
        XCTAssertEqual(told().offer, .openNotes)
        XCTAssertTrue(told().waits)
        XCTAssertNil(told(offer: false).offer, "the notes show already")
        XCTAssertEqual(told(doubtful: 2, unread: [2]).text, "Ноты готовы. 2 места под вопросом, страница 2 не прочитана.", "PD-17")
        XCTAssertEqual(told(unread: [2, 4]).text, "Ноты готовы. Страницы 2 и 4 не прочитаны.")
        XCTAssertEqual(told(doubtful: 1, unread: [2, 4, 5]).text, "Ноты готовы. 1 место под вопросом, 3 страницы не прочитаны.")
    }

    func testTheDoubtfulBarsAreReadFromTheCheck() {
        let check = CheckShelf(answer: #"{"flags": [], "open": 0, "doubtful": [{"bar": 3, "span": {"onset": 960, "end": 1920}}, {"bar": 9}], "unreadPages": [2], "readPages": [1, 3]}"#)
        XCTAssertEqual(check?.doubtful, [CheckShelf.DoubtfulBar(bar: 3, span: 960..<1920)])
        XCTAssertEqual(check?.unreadPages, [2])
    }
}
