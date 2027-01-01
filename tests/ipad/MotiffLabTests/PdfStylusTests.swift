import PDFKit
import XCTest

@testable import MotiffLab

/// The stylus and a finger on a PDF's pages (PdfStylus, PdfPen; #1304, #1135): where they write, what the pages and the piece keep of
/// it, and the steps, which are the PDF's own.
@MainActor
final class PdfStylusTests: XCTestCase {
    private var saved = PenState()

    override func setUp() async throws {
        saved = PenMemory.saved()
        PenMemory.keep(PenState())
    }

    override func tearDown() async throws {
        PenMemory.keep(saved)
    }

    /// A PDF of three pages on its screen, open for writing.
    private func session(_ name: String = "Scan.pdf") async throws -> PolkaPdfSession {
        let piece = try await OpenPiece.open(fileName: name, data: ScanSupport.scannedPdf(pages: 3), language: "ru").get()
        addTeardownBlock { _ = MusicCore.close(piece: piece.id) }
        let session = PolkaPdfSession(piece: piece)
        await session.appeared()
        let view = BarPdfView(frame: CGRect(x: 0, y: 0, width: 820, height: 1050))
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page))
        view.document = session.pdf.document
        view.showView(1)
        view.layoutIfNeeded()
        session.pdf.view = view
        session.pdf.attachTurns(to: view)
        session.pdf.attach(to: view)
        // The PDF holds its view weakly.
        addTeardownBlock { @MainActor in _ = view }
        session.pdf.shown(first: 1, last: 1)
        session.stylus.away = false
        XCTAssertTrue(session.stylus.writes.penOn)
        return session
    }

    /// A line across the middle of the page in view, `down` it.
    private func line(_ session: PolkaPdfSession, down: CGFloat = 0.5) throws -> [InkSample] {
        let view = try XCTUnwrap(session.pdf.view), page = try XCTUnwrap(view.currentPage)
        let box = view.convert(page.bounds(for: .cropBox), from: page)
        return stride(from: 0.3, through: 0.7, by: 0.05).map { InkSample(CGPoint(x: box.minX + $0 * box.width, y: box.minY + down * box.height)) }
    }

    private func write(_ session: PolkaPdfSession, down: CGFloat = 0.5) async throws {
        session.pdf.ink.ended(try line(session, down: down))
        await session.stylus.writes.keepLast()
    }

    func testTheStylusWritesOnAnOpenPageAloneAndItsPaletteHasOnlyWhatWrites() async throws {
        let session = try await session(), stylus = session.stylus, pencil = NSNumber(value: UITouch.TouchType.pencil.rawValue)
        let pan = try XCTUnwrap(session.pdf.view?.scroll).panGestureRecognizer
        XCTAssertFalse(session.pdf.ink.gesture.isEnabled, "the pencil is away: the stylus is a pointer")
        XCTAssertTrue(pan.allowedTouchTypes.contains(pencil))
        session.take(.draw(.pencil))
        XCTAssertTrue(session.pdf.ink.gesture.isEnabled && session.pdf.ink.gesture.allowedTouchTypes.contains(pencil))
        XCTAssertFalse(pan.allowedTouchTypes.contains(pencil))
        XCTAssertEqual(stylus.palette.items, [.back, .pencil, .marker, .eraser], "no bars to fill, choose or write about")
        try await write(session)
        XCTAssertEqual(session.pdf.strokes.map(\.page), [1])
        XCTAssertTrue(stylus.canGoBack)
        stylus.away = true
        XCTAssertFalse(session.pdf.ink.gesture.isEnabled, "something stands over the pages")
        XCTAssertFalse(stylus.canGoBack)
        stylus.away = false
        XCTAssertTrue(stylus.canGoBack, "the steps are there as long as the piece is open")
        XCTAssertFalse(session.pdf.ink.gesture.isEnabled, "and the pencil is away again")
        session.pdf.ink.pencil.perform(.palette, PencilPose())
        XCTAssertEqual(session.pencil, .draw(.pencil), "a squeeze turns the pencil on")
        XCTAssertNil(stylus.palette.open)
        session.pdf.ink.pencil.perform(.palette, PencilPose())
        XCTAssertNotNil(stylus.palette.open, "the next opens the palette")
    }

    func testAFingerWritesWithThePencilOnAndItsDotTakesThePanelsAway() async throws {
        let used = UserDefaults.standard.bool(forKey: StylusHand.usedKey)
        defer { UserDefaults.standard.set(used, forKey: StylusHand.usedKey) }
        UserDefaults.standard.set(false, forKey: StylusHand.usedKey)
        let session = try await session(), finger = NSNumber(value: UITouch.TouchType.direct.rawValue)
        session.take(.draw(.marker))
        XCTAssertEqual(session.pencil, .draw(.marker))
        XCTAssertEqual(session.pdf.ink.gesture.allowedTouchTypes.contains(finger), !InkInput.stylusPreferred)
        let dot = try XCTUnwrap(line(session).first)
        session.pdf.ink.ended([dot])
        await session.stylus.writes.keepLast()
        XCTAssertTrue(session.panels.away && !session.stylus.panel.shows)
        XCTAssertEqual(session.pdf.strokes.count, 0, "and leaves none")
        session.pdf.ink.ended([dot])
        await session.stylus.writes.keepLast()
        XCTAssertEqual(session.pdf.strokes.count, 1, "nothing to take away: it stays")
        session.take(nil)
        XCTAssertNil(session.pencil)
        XCTAssertFalse(session.pdf.ink.gesture.allowedTouchTypes.contains(finger))
        session.take(.draw(.pencil))
        session.stylus.away = true
        XCTAssertNil(session.pencil, "the capsule goes with the pages")
    }

    /// 4.11.9: a stroke led over the page's edge ends there, live and kept, and none begins beside the page.
    func testAStrokeEndsAtThePagesEdge() async throws {
        let session = try await session(), view = try XCTUnwrap(session.pdf.view), page = try XCTUnwrap(view.currentPage)
        let edge = view.convert(page.bounds(for: .cropBox), from: page), line = try line(session)
        let style = try XCTUnwrap(session.stylus.writes.liveStyle(at: line[0].point))
        let beyond = InkSample(CGPoint(x: edge.maxX + 5, y: edge.midY))
        XCTAssertEqual(style.cut(line + [beyond, line[0]]).count, line.count)
        XCTAssertNil(session.stylus.writes.liveStyle(at: beyond.point))
    }

    /// E-stylus-52: the pages count as written on until the stroke is kept.
    func testAStrokeIsBeingWrittenUntilItIsKept() async throws {
        let session = try await session(), pen = session.stylus.writes, ink = session.pdf.ink
        ink.hold(true, pencil: true)
        ink.ended(try line(session))
        ink.hold(false, pencil: true)
        XCTAssertTrue(pen.writing)
        await until { !pen.writing }
        XCTAssertFalse(pen.writing)
        XCTAssertTrue(pen.canUndo, "kept first")
    }

    /// #1496: the piece is to open again from its file: the stroke in hand is finished and kept first, then none begins and no step goes
    /// until the piece stays after all.
    func testNothingIsWrittenOnAPieceAboutToOpenAgain() async throws {
        let session = try await session(), ink = session.pdf.ink, piece = session.piece.id
        ink.hold(true, pencil: true)
        let resting = Task { await PieceFileKeeper.shared.rest(piece) }
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertFalse(ink.rests, "the stroke in hand is not cut short")
        ink.ended(try line(session))
        ink.hold(false, pencil: true)
        await resting.value
        XCTAssertEqual(session.pdf.strokes.count, 1, "kept before the file is written")
        XCTAssertTrue(session.stylus.writes.canUndo)
        XCTAssertFalse(ink.mayBegin(at: try line(session)[0].point))
        XCTAssertFalse(session.stylus.canGoBack)

        PieceFileKeeper.shared.goOn(piece)
        XCTAssertTrue(ink.mayBegin(at: try line(session)[0].point))
        XCTAssertTrue(session.stylus.canGoBack)
    }

    /// ST-16: the eraser takes what its ring covers and one step puts it back; a press let go took nothing.
    func testTheEraserCutsAndAStepPutsBack() async throws {
        let session = try await session(), pen = session.stylus.writes, pdf = session.pdf
        try await write(session)
        let whole = pdf.strokes
        let middle = try line(session)[4].point
        pen.rub([middle], reach: 6, lifted: false)
        XCTAssertEqual(pdf.shown(pdf.strokes).count, 2, "at once")
        pen.leaveRub()
        XCTAssertEqual(pdf.shown(pdf.strokes), whole)
        let palette = session.stylus.palette, tip = StylusPalette.Tip(at: middle)
        palette.squeezed(at: tip)
        palette.came(to: tip)
        pdf.ink.rubbed([middle], 6, false, [InkSample(middle)])
        pdf.ink.rubbed([], 6, true, [InkSample(middle)])
        palette.left()
        await pen.keepLast()
        XCTAssertEqual(pdf.strokes, whole, "a dot beside the open palette only closes it")
        pen.rub([middle], reach: 6, lifted: false)
        pen.rub([], reach: 6, lifted: true)
        await pen.keepLast()
        XCTAssertEqual(pdf.strokes.count, 2)
        session.stylus.back()
        await pen.keepLast()
        XCTAssertEqual(pdf.strokes.map(\.id), whole.map(\.id))
        session.stylus.forward()
        await pen.keepLast()
        XCTAssertEqual(pdf.strokes.count, 2)
    }

    /// B-73 on a PDF: the page in view alone loses its drawings, and «Вернуть» brings them back.
    func testAllTheDrawingsOfThePageGoAndComeBack() async throws {
        let session = try await session(), pdf = session.pdf
        try await write(session)
        try await write(session, down: 0.6)
        let other = try XCTUnwrap(DocumentStroke(id: "other", tool: "pen", colour: "graphite", size: 0.16, page: 3,
                                                box: CGRect(x: 0, y: 0, width: 595, height: 842), points: [(CGPoint(x: 10, y: 10), 0.5), (CGPoint(x: 90, y: 10), 0.5)]))
        await pdf.change(.documentInkAdd, ["strokes": [other.fields]])
        var asked: ClosedRange<Int>?
        session.askErase { asked = $0 }
        await until { asked != nil }
        XCTAssertEqual(asked, 1...1)
        session.erase(1...1)
        await until { session.told.notice != nil }
        XCTAssertEqual(pdf.strokes.map(\.id), ["other"])
        XCTAssertEqual(session.told.notice?.offer, .putDrawingsBack)
        session.stylus.back()
        await session.stylus.writes.keepLast()
        XCTAssertEqual(pdf.strokes.count, 3)
        XCTAssertNil(session.told.notice, "nothing more to put back")
    }

    func testAPageWithNoDrawingsSaysSoInsteadOfAsking() async throws {
        let session = try await session()
        session.askErase { _ in XCTFail("nothing to ask") }
        await until { session.told.notice != nil }
        XCTAssertNil(session.told.notice?.offer)
    }

    /// A step on a page out of view turns there first.
    func testAStepOutOfViewShowsItsPageFirst() async throws {
        let session = try await session()
        try await write(session)
        session.pdf.shown(first: 3, last: 3)
        var went: [Int] = []
        session.stylus.goes = { went.append($0) }
        session.stylus.back()
        await session.stylus.writes.keepLast()
        XCTAssertEqual(went, [1])
        XCTAssertTrue(session.pdf.strokes.isEmpty)
    }

    /// #1304: the marks on the PDF and those on the notes are apart, and so are the steps.
    func testThePdfBesideTheNotesKeepsItsMarksApart() async throws {
        let example = try XCTUnwrap(OpenPiece.example, "the example piece is in the app")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        _ = MusicCore.call(piece: piece.id, "sources.document", facadeRequest(["pdf": ScanSupport.scannedPdf(pages: 3).base64EncodedString(), "pages": 3]))
        let pdf = PdfController(), pen = PdfPen(pdf)
        await pdf.load(piece: piece.id, beside: true, text: UIText.of("ru"))
        XCTAssertNil(pdf.problem)
        let stroke = try XCTUnwrap(DocumentStroke(id: "s1", tool: "pen", colour: "carmine", size: 0.16, page: 2,
                                                 box: CGRect(x: 0, y: 0, width: 595, height: 842), points: [(CGPoint(x: 10, y: 10), 0.5), (CGPoint(x: 90, y: 10), 0.5)]))
        await pdf.change(.documentInkAdd, ["strokes": [stroke.fields]])
        let onPage = await pen.strokes(on: 2...2)
        XCTAssertEqual(onPage.map(\.id), ["s1"])
        XCTAssertEqual((facadeObject(PieceCore(piece: piece.id).send(.marks))?["ink"] as? [Any])?.count, 0, "the notes show none of it")
    }
}
