import Combine
import XCTest
@testable import MotiffLab

/// The notes of a PDF read on the iPad (canvas PD-15 to PD-17, PD-19; #1133): what the pages read tell, the reading on the
/// piece's screen and after it was left, stopped and refused, and what is told of the notes that
/// came. Several pieces one after another: PdfNotesQueueTests. The PDFs are the
/// vector reader's own fixtures, in the public domain.
@MainActor
final class PdfNotesReadingTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private var checks: PdfChecks!
    /// The queue's owner, as the library is in the app.
    private var held: PdfNotesReadings!
    private let whole = PdfCheck(kind: .whole, read: [1, 2, 3], unread: [])

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("library-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "PdfNotesReadingTests"))
        defaults.removePersistentDomain(forName: "PdfNotesReadingTests")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.removeItem(at: checksFile.url)
        defaults.removePersistentDomain(forName: "PdfNotesReadingTests")
    }

    private var checksFile: PdfCheckFile { PdfCheckFile(url: folder.appendingPathExtension("json")) }

    // MARK: - The pages read

    private func answer(_ page: Int, of count: Int, _ kind: String, reason: String? = nil, check: String? = nil) -> String {
        var object: [String: Any] = ["engine": "vector 2", "pages": count, "page": page, "kind": kind]
        object["reason"] = reason
        if let check { object["check"] = ["kind": check, "read": [3], "unread": [["page": 2, "reason": "image"]]] }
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
        XCTAssertTrue(pages.take(answer(2, of: 3, "scan", reason: "image")))
        XCTAssertNil(pages.check, "the last page brings what they say together")
        XCTAssertTrue(pages.take(answer(3, of: 3, "read", check: "part")))
        XCTAssertNil(pages.next)
        XCTAssertEqual(pages.check, PdfCheck(kind: .part, read: [3], unread: [PdfCheck.Unread(page: 2, reason: "image")]))
        XCTAssertEqual([pages.blank, pages.unread, pages.read], [[1], [2], [3]])

        let request = pages.request(score: "<score/>", language: "en", now: Date())
        XCTAssertEqual(request["musicXml"] as? String, Data("<score/>".utf8).base64EncodedString())
        XCTAssertEqual(request["engine"] as? String, "vector 2")
        XCTAssertEqual(request["pages"] as? Int, 3)
        XCTAssertEqual(["blank", "unread", "read"].map { request[$0] as? [Int] }, [[1], [2], [3]])
        XCTAssertEqual((request["reports"] as? [String])?.count, 1, "one for each page of the notes")
    }

    // MARK: - The reading

    /// The PDF added to a library and on its screen, and the reading of its notes.
    private func opened(_ pdf: Data, _ name: String) async throws -> (library: LibraryModel, readings: PdfNotesReadings, reading: PdfNotesReading, piece: OpenPiece) {
        let folder = folder!
        let library = LibraryModel(language: "en", folder: { folder }, defaults: defaults)
        await library.open(.success(try picked(pdf, name)))
        let piece = try XCTUnwrap(library.piece)
        addTeardownBlock { @MainActor in
            for id in Set([piece.id, library.piece?.id ?? piece.id]) { _ = await MusicCore.run { MusicCore.close(piece: id) } }
        }
        XCTAssertTrue(piece.isDocument)
        checks = PdfChecks(library: library, file: checksFile)
        let readings = PdfNotesReadings(library: library, checks: checks)
        held = readings
        let reading = try XCTUnwrap(readings.reading(of: piece))
        XCTAssertTrue(readings.reading(of: piece) === reading, "one for the piece, however often its screen is made")
        reading.opened(piece.id)
        return (library, readings, reading, piece)
    }

    /// The PDF in a file of that name, as one picked in «Файлы».
    private func picked(_ pdf: Data, _ name: String) throws -> URL {
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("picked-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: place) }
        let url = place.appendingPathComponent(name)
        try pdf.write(to: url)
        return url
    }

    private func furElise() throws -> Data {
        try Data(contentsOf: ScanSupport.promenade.deletingLastPathComponent().appendingPathComponent("fur-elise-a4.pdf"))
    }

    private func offered(_ reading: PdfNotesReading) async throws {
        if checks.result(of: reading.file) == nil {
            reading.look()
            XCTAssertEqual(reading.step, .looking)
        } else {
            reading.look()
        }
        try await ScanSupport.wait("the notes can be read") { reading.step == .offered(self.whole) }
    }

    /// PD-15 to PD-17: looked, read, in the piece's file with its PDF, and shown once in place of the PDF alone.
    func testTheNotesComeIntoThePieceOnTheScreen() async throws {
        let (library, readings, reading, piece) = try await opened(furElise(), "Elise.pdf")
        let file = try XCTUnwrap(piece.file)
        XCTAssertTrue(reading.mayAsk)
        try await offered(reading)
        XCTAssertEqual(checks.result(of: file), whole, "the library says it too")

        reading.start(ahead: true)
        XCTAssertFalse(reading.mayAsk)
        XCTAssertEqual([reading.page, reading.count], [1, 3], "as many pages as the check found")
        try await ScanSupport.wait("the notes read", seconds: 60) { reading.step == .ready }
        XCTAssertEqual(reading.page, 3)
        let kept = await PieceSummary.read(file)
        XCTAssertEqual([kept?.hasNotes, kept?.document], [true, true])
        XCTAssertEqual(kept?.documentPages.count, 3)
        XCTAssertNil(readings.landing(of: piece), "the PDF alone is still on the screen")

        // The PDF's screen writes the file as it goes: the notes are in its piece too.
        try await ProjectFiles.save(piece: piece.id, to: file)
        let saved = await PieceSummary.read(file)
        XCTAssertEqual(saved?.hasNotes, true)

        readings.show(piece, onNotes: true)
        try await ScanSupport.wait("the piece with its notes") { library.piece?.isDocument == false }
        let whole = try XCTUnwrap(library.piece)
        XCTAssertFalse(whole.pages.isEmpty)
        XCTAssertEqual(readings.landing(of: whole), .notesOfPdf(shown: true))
        readings.landed(whole)
        XCTAssertNil(readings.landing(of: whole), "told once")
    }

    func testThePieceLeftWhileItIsReadGetsItsNotesInItsFile() async throws {
        let (library, readings, reading, piece) = try await opened(furElise(), "Elise.pdf")
        try await offered(reading)
        reading.start(ahead: true)
        library.piece = nil
        reading.left(piece.id)
        try await ScanSupport.wait("the notes read", seconds: 60) { reading.step == .ready }
        let kept = try await PieceSummary.read(XCTUnwrap(piece.file))
        XCTAssertEqual([kept?.hasNotes, kept?.document], [true, true])
        try await library.openProject(XCTUnwrap(piece.file))
        let next = try XCTUnwrap(library.piece)
        XCTAssertFalse(next.isDocument)
        XCTAssertEqual(readings.landing(of: next), .notesOfPdf(shown: false), "it is told there")
    }

    /// A screen whose last stroke is kept only when it is asked for.
    private final class LateStroke: PieceWorkKeeping {
        let piece: Int32
        private var kept = false

        init(_ piece: Int32) { self.piece = piece }

        func keepLast() async {
            guard !kept else { return }
            kept = true
            let points = [(CGPoint(x: 10, y: 10), 0.5), (CGPoint(x: 90, y: 10), 0.5)]
            guard let stroke = DocumentStroke(id: "late", tool: "pen", colour: "graphite", size: 0.16, page: 1,
                                              box: CGRect(x: 0, y: 0, width: 595, height: 842), points: points) else { return }
            let request = facadeRequest(["strokes": [stroke.fields]]), piece = piece
            _ = await MusicCore.run { PieceCore(piece: piece).send(.documentInkAdd, request) }
        }
    }

    /// The piece opens again from its file: a stroke written on its PDF just before is there.
    func testAStrokeJustWrittenIsThereAsThePieceOpensAgain() async throws {
        let (library, readings, _, piece) = try await opened(furElise(), "Elise.pdf")
        let screen = LateStroke(piece.id)
        PieceFileKeeper.shared.keep(piece, with: screen)
        readings.show(piece, onNotes: false)
        try await ScanSupport.wait("the piece opened again") { library.piece.map { $0.id != piece.id } ?? false }
        let pdf = PdfController()
        await pdf.load(piece: try XCTUnwrap(library.piece).id, beside: false, text: UIText.of("en"))
        XCTAssertEqual(pdf.strokes.map(\.id), ["late"])
        withExtendedLifetime(screen) {}
    }

    /// The piece opens again by itself: the musician who went back to the library meanwhile, or is deleting it, stays there.
    func testAPieceLeftOrBeingDeletedDoesNotComeBackByItself() async throws {
        let (library, _, _, piece) = try await opened(furElise(), "Elise.pdf")
        let again = Task { await library.reopen(piece) }
        for _ in 0..<1000 where !library.opening { await Task.yield() }
        XCTAssertTrue(library.opening)
        library.piece = nil
        await again.value
        XCTAssertNil(library.piece)

        library.piece = piece
        PieceFileKeeper.discard(piece: piece.id)
        await library.reopen(piece)
        XCTAssertEqual(library.piece?.id, piece.id)
        PieceFileKeeper.takeBack(piece: piece.id)
        await library.reopen(piece)
        XCTAssertNotEqual(library.piece?.id, piece.id, "in its own place it does")
    }

    /// The name of a piece deleted is free: what was read for it is not another's.
    func testAnotherPieceOfTheSameNameGetsNothingOfAPieceDeleted() async throws {
        let (library, readings, reading, piece) = try await opened(furElise(), "Elise.pdf")
        let file = try XCTUnwrap(piece.file)
        try await offered(reading)
        reading.start(ahead: true)
        library.piece = nil
        reading.left(piece.id)
        try await ScanSupport.wait("the notes read", seconds: 60) { reading.step == .ready }
        await library.delete(file)

        await library.open(.success(try picked(Data(contentsOf: ScanSupport.promenade), "Elise.pdf")))
        let next = try XCTUnwrap(library.piece)
        addTeardownBlock { _ = await MusicCore.run { MusicCore.close(piece: next.id) } }
        XCTAssertEqual(next.file?.standardizedFileURL, file.standardizedFileURL, "the same file's name")
        let its = try XCTUnwrap(readings.reading(of: next))
        XCTAssertFalse(its === reading)
        its.opened(next.id)
        XCTAssertEqual(its.step, .none)
        try await Task.sleep(for: .milliseconds(500))
        let kept = await PieceSummary.read(file)
        XCTAssertEqual(kept?.hasNotes, false)
        await checks.keep(PdfCheck(kind: .text, read: [], unread: []), of: file, project: reading.project)
        XCTAssertNil(checks.result(of: file), "nor what its PDF turned out to be")
    }

    /// The piece deleted while its notes are read stays deleted.
    func testAPieceDeletedWhileItIsReadIsNotWrittenAgain() async throws {
        let (library, _, reading, piece) = try await opened(furElise(), "Elise.pdf")
        let file = try XCTUnwrap(piece.file)
        try await offered(reading)
        reading.start(ahead: true)
        library.piece = nil
        reading.left(piece.id)
        try FileManager.default.removeItem(at: file)
        try await ScanSupport.wait("the reading over", seconds: 60) { reading.step == .failed }
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testAReadingStoppedOrNotBegunLeavesThePdfAsItWas() async throws {
        let (_, _, reading, piece) = try await opened(furElise(), "Elise.pdf")
        try await offered(reading)
        reading.start(ahead: true)
        reading.stop()
        XCTAssertEqual(reading.step, .none)
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(reading.step, .none, "what was being read has no effect")
        let kept = try await PieceSummary.read(XCTUnwrap(piece.file))
        XCTAssertEqual(kept?.hasNotes, false)

        try await offered(reading)
        reading.left(piece.id)
        XCTAssertEqual(reading.step, .none, "«Прочитать ноты» was not pressed")
        reading.look()
        XCTAssertEqual(reading.step, .none, "there is no piece on the screen to look at")
    }

    /// Every page read, the notes go into the file: what can no longer be stopped is not offered to be.
    func testNothingStopsTheNotesOnTheirWayIntoTheFile() async throws {
        let (_, _, reading, piece) = try await opened(furElise(), "Elise.pdf")
        try await offered(reading)
        var steps: [PdfNotesReading.Step] = []
        let following = reading.$step.sink { step in
            steps.append(step)
            // Pressed just as the last page is done.
            if step == .placing { DispatchQueue.main.async { MainActor.assumeIsolated { reading.stop() } } }
        }
        defer { following.cancel() }
        reading.start(ahead: true)
        try await ScanSupport.wait("the notes read", seconds: 60) { reading.step == .ready }
        XCTAssertEqual(steps, [.offered(whole), .queued, .reading, .placing, .ready])
        let kept = try await PieceSummary.read(XCTUnwrap(piece.file))
        XCTAssertEqual(kept?.hasNotes, true)
    }

    /// music-core not answering says nothing of the PDF: it failed, and may be asked again.
    func testAPieceThatCannotBeReadAtAllFails() async throws {
        let (_, _, reading, piece) = try await opened(ScanSupport.scannedPdf(pages: 1), "Photos.pdf")
        _ = await MusicCore.run { MusicCore.close(piece: piece.id) }
        reading.look()
        try await ScanSupport.wait("tried") { reading.step != .looking }
        XCTAssertEqual(reading.step, .failed)
        reading.told()
        XCTAssertEqual(reading.step, .none)
    }

    func testThePieceOpensAgainOnlyWhereItBreaksNothing() {
        typealias Quiet = PolkaPdfNotesFollow.Quiet
        XCTAssertTrue(Quiet().holds)
        for busy in [Quiet(panelsAway: true), Quiet(covered: true), Quiet(metronome: true), Quiet(sightReading: true), Quiet(writing: true)] { XCTAssertFalse(busy.holds, "\(busy)") }
    }

    /// Under a recording of the piece a failure waits for the pages (E-toprow-7).
    func testAFailureIsToldOnceThePagesAreSeen() {
        XCTAssertTrue(PolkaPdfNotesFollow.tells(.failed, asking: false, panelsAway: false, covered: false))
        XCTAssertFalse(PolkaPdfNotesFollow.tells(.failed, asking: false, panelsAway: false, covered: true))
        XCTAssertFalse(PolkaPdfNotesFollow.tells(.failed, asking: true, panelsAway: false, covered: false), "the panel says it")
        XCTAssertTrue(PolkaPdfNotesFollow.tells(.failed, asking: true, panelsAway: true, covered: false))
        XCTAssertFalse(PolkaPdfNotesFollow.tells(.reading, asking: false, panelsAway: false, covered: false))
    }

    /// PD-19.
    func testAPdfOfPhotosIsRefusedAsAScan() async throws {
        let (_, _, reading, _) = try await opened(ScanSupport.scannedPdf(pages: 2), "Photos.pdf")
        reading.look()
        try await ScanSupport.wait("looked through") { reading.step != .looking }
        let scan = PdfCheck(kind: .scan, read: [], unread: [1, 2].map { PdfCheck.Unread(page: $0, reason: "image") })
        XCTAssertEqual(reading.step, .refused(scan))
        XCTAssertTrue(reading.mayAsk, "asked again, it says so again")
        reading.start(ahead: true)
        XCTAssertEqual(reading.step, .refused(scan))
    }

    /// The PDF checked before, by the library or here: the answer is that one, at once.
    func testAPdfCheckedBeforeIsAnsweredAtOnce() async throws {
        let (_, _, reading, piece) = try await opened(ScanSupport.scannedPdf(pages: 1), "Photos.pdf")
        let part = PdfCheck(kind: .part, read: [1], unread: [PdfCheck.Unread(page: 2, reason: "font")])
        try await checks.keep(part, of: XCTUnwrap(piece.file), project: piece.own?.id)
        reading.look()
        XCTAssertEqual(reading.step, .offered(part), "nothing is read a second time")

        // It ends otherwise than was promised: the library says so from here on.
        reading.start(ahead: true)
        try await ScanSupport.wait("read") { if case .refused = reading.step { true } else { false } }
        try await ScanSupport.wait("kept") { self.checks.result(of: reading.file)?.kind == .scan }
    }

    func testPagesThatCameToNoNotesTogetherAreUnread() {
        let check = PdfCheck(kind: .part, read: [1, 3], unread: [PdfCheck.Unread(page: 2, reason: "image")])
        XCTAssertEqual([check.unjoined.kind == .unreadable, check.unjoined.unread.map(\.page) == [1, 2, 3], check.unjoined.read.isEmpty], [true, true, true])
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
