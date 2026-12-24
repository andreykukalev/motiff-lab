import PDFKit
import XCTest
@testable import MotiffLab

/// A piece that is only a PDF on its screen (kit rules, «PDF без нот (PS-09)»; canvas PS-09, PS-16): what the shelf and the
/// strip show of its pages, how it is added, and the page it opens at again.
@MainActor
final class PolkaPdfTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("library-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaPdfTests"))
        defaults.removePersistentDomain(forName: "PolkaPdfTests")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: "PolkaPdfTests")
    }

    private func library() -> LibraryModel {
        let folder = folder!
        return LibraryModel(language: "en", folder: { folder }, defaults: defaults)
    }

    /// A PDF of `count` empty A4 pages in a file named `name`, asking for a password when one is given.
    private func file(_ name: String, pages count: Int, password: String? = nil) throws -> URL {
        let format = UIGraphicsPDFRendererFormat()
        if let password {
            format.documentInfo = [kCGPDFContextUserPassword as String: password, kCGPDFContextOwnerPassword as String: password]
        }
        let data = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842), format: format).pdfData { context in
            for _ in 0..<count { context.beginPage() }
        }
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("picked-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: place) }
        let url = place.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    private func projects() -> [URL] { ProjectFiles.list(in: folder).map(\.url) }

    // MARK: - The pages in words

    func testAnArrowLeadsToThePageItBringsIntoView() {
        XCTAssertEqual(PolkaPdfSession.next(forward: true, first: 1, last: 2, count: 5), 3, "PS-09: 1–2 of 5, forward 3")
        XCTAssertNil(PolkaPdfSession.next(forward: false, first: 1, last: 2, count: 5), "nothing before the first")
        XCTAssertEqual(PolkaPdfSession.next(forward: false, first: 2, last: 3, count: 5), 1)
        XCTAssertNil(PolkaPdfSession.next(forward: true, first: 4, last: 5, count: 5))
        XCTAssertNil(PolkaPdfSession.next(forward: true, first: 1, last: 1, count: 1), "a PDF of one page")
        XCTAssertNil(PolkaPdfSession.next(forward: false, first: 1, last: 1, count: 1))
        XCTAssertEqual(PolkaPdfSession.numbers(first: 1, last: 2), "1–2")
        XCTAssertEqual(PolkaPdfSession.numbers(first: 5, last: 5), "5")
        XCTAssertEqual(PolkaPdfSession.shown(landscape: true).size, .two)
        XCTAssertEqual(PolkaPdfSession.shown(landscape: false).size, .page)
    }

    /// Canvas PS-09 to the point: five pages across 1194, each with its number.
    func testTheStripHasALineForEachPage() {
        let map = PolkaPdfStrip.Map(count: 5, shown: 1...2, width: 1_194)
        XCTAssertEqual(map.line(1).lowerBound, 26, accuracy: 0.1)
        XCTAssertEqual(map.line(1).upperBound, 246.4, accuracy: 0.1)
        XCTAssertEqual(map.line(5).lowerBound, 947.6, accuracy: 0.1)
        XCTAssertEqual(map.line(5).upperBound, 1_168, accuracy: 0.1)
        XCTAssertEqual(map.marks.map(\.words), ["1", "2", "3", "4", "5"])
        XCTAssertEqual(map.marks.map(\.inView), [true, true, false, false, false])
        XCTAssertEqual(map.marks[2].x, 597, accuracy: 0.1)
    }

    /// E-pdf-13: the numbers of many pages never stand on each other, and the pages in view have theirs.
    func testTheNumbersOfManyPagesKeepApart() {
        for (count, width) in [(30, 1_194), (100, 1_194), (100, 744), (400, 834)] as [(Int, CGFloat)] {
            for page in [1, count / 2, count - 1] {
                let map = PolkaPdfStrip.Map(count: count, shown: page...(page + 1), width: width)
                XCTAssertEqual(map.marks.filter(\.inView).map(\.words), ["\(page)–\(page + 1)"])
                let places = map.marks.map(\.x).sorted()
                XCTAssertGreaterThan(places.count, 5, "\(count) pages")
                for (one, next) in zip(places, places.dropFirst()) { XCTAssertGreaterThan(next - one, 40, "\(count) pages, \(page)") }
                XCTAssertLessThanOrEqual(map.line(count).upperBound, width - 26 + 0.1)
            }
        }
    }

    // MARK: - Adding and opening

    func testAPdfAddedOpensNamedByItsFileAndComesBackToThePageLeft() async throws {
        let library = library()
        await PolkaLibraryAdding().add([try file("Прелюдии.pdf", pages: 5)], as: .pdf, to: library)
        let piece = try XCTUnwrap(library.piece, "the PDF is on the screen")
        addTeardownBlock { _ = await MusicCore.run { MusicCore.close(piece: piece.id) } }
        XCTAssertTrue(piece.isDocument)
        XCTAssertEqual(piece.title, "Прелюдии")
        XCTAssertEqual(projects().count, 1)

        let session = PolkaPdfSession(piece: piece)
        await session.appeared()
        XCTAssertEqual(session.pdf.pageCount, 5)
        XCTAssertTrue(session.mayHidePanels)
        XCTAssertEqual(session.pdf.startPage, 1)
        let id = try XCTUnwrap(session.pdf.projectId)
        addTeardownBlock { UserDefaults.standard.removeObject(forKey: PdfController.pageKey(id)) }
        session.pdf.shown(first: 3, last: 4)
        let file = try XCTUnwrap(piece.file)
        try await ProjectFiles.save(piece: piece.id, to: file, now: Date(timeIntervalSince1970: 0))
        let saved = expectation(description: "its file written")
        session.disappeared { url in
            XCTAssertEqual(url, file)
            saved.fulfill()
        }
        await fulfillment(of: [saved], timeout: 10)
        let summary = await PieceSummary.read(file)
        let opened = try XCTUnwrap(summary?.opened)
        XCTAssertLessThan(abs(opened.timeIntervalSinceNow), 60, "«По дате открытия» has it as opened now")

        let again = PolkaPdfSession(piece: piece)
        await again.appeared()
        XCTAssertEqual(again.pdf.startPage, 3)
    }

    /// Canvas B-139: a PDF that asks for a password and a damaged one make no piece, each told by its name with why.
    func testAPdfThatDoesNotOpenMakesNoPieceAndSaysWhy() async throws {
        let library = library()
        let adding = PolkaLibraryAdding()
        await adding.add([try file("Locked.pdf", pages: 1, password: "secret")], as: .pdf, to: library)
        XCTAssertEqual(adding.notAdded, PolkaNotAdded(picked: 1, files: [PolkaNotAdded.File(name: "Locked.pdf", reason: .locked)]))
        let damaged = try file("Damaged.pdf", pages: 1)
        try Data("%PDF-1.7 and nothing more".utf8).write(to: damaged)
        await adding.add([damaged], as: .pdf, to: library)
        XCTAssertEqual(adding.notAdded, PolkaNotAdded(picked: 1, files: [PolkaNotAdded.File(name: "Damaged.pdf", reason: .unreadablePdf)]))
        XCTAssertNil(library.piece)
        XCTAssertTrue(projects().isEmpty)
    }

    /// A piece with notes and a PDF that a version before 2.0 left in its PDF opens as its notes: this screen has no sound.
    func testAPieceWithNotesLeftInItsPdfOpensAsItsNotes() async throws {
        let library = library()
        let notes = try XCTUnwrap(KitPiece.example)
        let score = try file(notes.fileName, pages: 1)
        try notes.data.write(to: score)
        await library.open(.success(score))
        let piece = try XCTUnwrap(library.piece)
        addTeardownBlock { _ = await MusicCore.run { MusicCore.close(piece: piece.id) } }
        let project = try XCTUnwrap(piece.file)
        let sources = SourcesController()
        await sources.load(piece: piece.id, file: project)
        await sources.addPages(try Data(contentsOf: file("Score.pdf", pages: 2)), fileName: "Score.pdf", kind: "pdf")
        library.piece = nil
        RecentPieces.save(RecentPieces.opening(project.lastPathComponent, pdf: true, at: Date(), in: library.recent), folder, to: defaults)

        let next = self.library()
        await next.reload()
        let reopened = await next.reopenLast()
        XCTAssertTrue(reopened)
        let again = try XCTUnwrap(next.piece)
        addTeardownBlock { _ = await MusicCore.run { MusicCore.close(piece: again.id) } }
        XCTAssertFalse(again.isDocument)
    }

    /// The mark of a turn's time ends as the pages it brings are at rest (`PolkaPdfSession.turned`).
    func testATurnTellsThatItsPagesAreAtRest() async throws {
        let pdf = PdfController()
        let (view, window, rests) = try await laidOut(pdf, landscape: false, at: 1)
        defer { window.isHidden = true }
        let before = rests()
        view.turn(1)
        view.layoutIfNeeded()
        try await until { rests() > before }
        XCTAssertEqual(view.first, 2)
    }

    /// «PDF | Ноты» (E-pdf-18): the pages opened at the last one, two side by side, and the iPad turned upright show the
    /// page before it, and no page was turned; one page back is a turn, though the page left is still in view.
    func testATurnOfTheIPadIsNoTurnOfAPage() async throws {
        let (upright, first, _) = try await laidOut(PdfController(), landscape: true, at: 3)
        defer { first.isHidden = true }
        XCTAssertEqual(upright.first, 2, "the last two")
        upright.apply(PolkaPdfSession.shown(landscape: false), landscape: false)
        XCTAssertEqual(upright.first, 2)
        XCTAssertFalse(upright.turned)
        let (turned, second, _) = try await laidOut(PdfController(), landscape: true, at: 3)
        defer { second.isHidden = true }
        turned.turn(1)
        XCTAssertFalse(turned.turned, "nothing further")
        turned.turn(-1)
        XCTAssertEqual(turned.first, 1)
        XCTAssertTrue(turned.turned)
    }

    /// Three pages shown as the PDF's screen shows them, at rest on `page`, and how many times they have come to rest.
    private func laidOut(_ pdf: PdfController, landscape: Bool, at page: Int) async throws -> (BarPdfView, UIWindow, () -> Int) {
        var rests = 0
        pdf.rested = { rests += 1 }
        let view = BarPdfView()
        view.apply(PolkaPdfSession.shown(landscape: landscape), landscape: landscape)
        view.document = PDFDocument(data: try Data(contentsOf: file("Three.pdf", pages: 3)))
        pdf.attachTurns(to: view)
        let window = UIWindow(frame: landscape ? CGRect(x: 0, y: 0, width: 1_194, height: 700) : CGRect(x: 0, y: 0, width: 820, height: 1_050))
        view.frame = window.bounds
        window.addSubview(view)
        window.isHidden = false
        view.showView(page)
        view.layoutIfNeeded()
        try await until { rests > 0 }
        return (view, window, { rests })
    }

    private func until(_ holds: () -> Bool) async throws {
        for _ in 0..<500 where !holds() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(holds())
    }

    // MARK: - The panels and the arrows' ends

    /// With no pages on the screen (still read, or unreadable) nothing would bring the panels back, so they do not go.
    func testThePanelsStayWhileThereAreNoPagesToTouch() {
        let session = PolkaPdfSession(piece: OpenPiece(id: 0, title: "Scan", pages: [], timemap: "", isDocument: true))
        XCTAssertFalse(session.mayHidePanels)
    }

    func testATouchOfAPagePutsThePanelsAwayAndTheNextBringsThemBack() {
        let session = PolkaPdfSession(piece: OpenPiece(id: 0, title: "Scan", pages: [], timemap: "", isDocument: true))
        session.paperTouched()
        XCTAssertTrue(session.panels.away)
        session.paperTouched()
        XCTAssertFalse(session.panels.away)
    }

    /// E-pdf-12: an arrow at an end is pressed and says so.
    func testAnArrowAtTheEndSaysThereIsNothingFurther() {
        let session = PolkaPdfSession(piece: OpenPiece(id: 0, title: "Scan", pages: [], timemap: "", isDocument: true))
        session.pdf.shown(first: 1, last: 1)
        session.turn(forward: false)
        XCTAssertEqual(session.told.notice?.text, session.text["polkaPdf.nowhere"])
    }
}
