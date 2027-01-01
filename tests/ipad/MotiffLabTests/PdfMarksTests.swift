import PDFKit
import XCTest

@testable import MotiffLab

/// The strokes over a PDF's pages (PdfInkPages, PdfController.markPages, markInk): E-pdf-61, the app that hung after long strokes were
/// rubbed out on a PDF, every one of their pieces made anew at every move; and E-stylus-64, a line as sharp as the screen at any zoom.
@MainActor
final class PdfMarksTests: XCTestCase {
    private static let box = CGRect(x: 0, y: 0, width: 1_000, height: 400)

    /// A PDF of three pages, 1000 by 400, with its pen and no view; its first page `turn` degrees turned.
    private func opened(file: URL? = nil, turn: Int = 0) async throws -> (pdf: PdfController, piece: OpenPiece) {
        var data = ScanSupport.scannedPdf(pages: 3)
        if turn != 0 {
            let document = try XCTUnwrap(PDFDocument(data: data))
            document.page(at: 0)?.rotation = turn
            data = try XCTUnwrap(document.dataRepresentation())
        }
        var piece = try await OpenPiece.open(fileName: "Scan.pdf", data: data, language: "ru").get()
        piece.file = file
        addTeardownBlock { [id = piece.id] in _ = MusicCore.close(piece: id) }
        let pdf = PdfController()
        await pdf.load(piece: piece.id, text: UIText.of("ru"))
        return (pdf, piece)
    }

    /// A line across the page at `y`, up from its bottom.
    private func line(_ id: String, _ tool: String = "pen", y: CGFloat, page: Int = 1) throws -> DocumentStroke {
        let points = stride(from: 300, through: 700, by: 10).map { (CGPoint(x: CGFloat($0), y: y), 0.5) }
        return try XCTUnwrap(DocumentStroke(id: id, tool: tool, colour: "graphite", size: 0.6, page: page, box: Self.box, points: points))
    }

    private func ink(_ pdf: PdfController, page: Int = 1) -> PdfInkLook? {
        pdf.document?.page(at: page - 1).flatMap { pdf.inkPages.look(of: $0) }
    }

    /// Whether the strokes of page 1 have ink within 3 points of the place, up from the page's bottom.
    private func isInked(_ pdf: PdfController, x: Int, y: Int) throws -> Bool {
        let page = try XCTUnwrap(pdf.document?.page(at: 0)), size = Self.box.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let picture = UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            UIColor.white.setFill()
            renderer.fill(Self.box)
            pdf.inkPages.draw(over: page, size: size, in: renderer.cgContext)
        }
        let image = try XCTUnwrap(picture.cgImage), grey = try XCTUnwrap(PdfAhead.grey(image))
        return (400 - y - 3...400 - y + 3).contains { grey[$0 * image.width + x] < 160 }
    }

    func testOnlyWhereTheEraserPassesThePageIsDrawnAgainHoweverManyPiecesThereAre() async throws {
        let (pdf, _) = try await opened()
        let lines = try (1...12).map { try line("pen\($0)", y: CGFloat($0 * 25)) } + [try line("marker", "highlighter", y: 350)]
        for stroke in lines { await pdf.change(.documentInkAdd, ["strokes": [stroke.fields]]) }
        XCTAssertTrue(try isInked(pdf, x: 500, y: 100))

        // The eraser goes up through every line of the pen's, ten times: 132 pieces.
        var eraser = PageEraser(page: 1, box: Self.box, reach: 5)
        pdf.shown = { eraser.shown($0) }
        for x in stride(from: 320, through: 680, by: 40) {
            _ = eraser.move(to: [CGPoint(x: x, y: 8), CGPoint(x: x, y: 320)], over: pdf.strokes)
            let before = ink(pdf)
            pdf.markInk(on: 1)
            let changed = try XCTUnwrap(ink(pdf)).changed(from: before)
            XCTAssertLessThan(changed.maxY, 330, "the marker's line, which it missed, is not drawn again")
            _ = eraser.move(to: [CGPoint(x: 20, y: 320), CGPoint(x: 20, y: 8)], over: pdf.strokes)
        }
        XCTAssertGreaterThan(eraser.shown(pdf.strokes).count, 100)
        XCTAssertFalse(try isInked(pdf, x: 520, y: 100), "rubbed out")
        XCTAssertTrue(try isInked(pdf, x: 500, y: 100), "a piece left between two passes")
        pdf.shown = { $0 }
        pdf.markPages()
        XCTAssertTrue(try isInked(pdf, x: 520, y: 100), "the press taken back")
    }

    func testAStrokeOnOnePageIsOnThatPageAlone() async throws {
        let (pdf, _) = try await opened()
        await pdf.change(.documentInkAdd, ["strokes": [try line("a", y: 100, page: 2).fields]])
        await pdf.change(.documentInkAdd, ["strokes": [try line("b", y: 100).fields]])
        XCTAssertEqual([ink(pdf)?.ids, ink(pdf, page: 2)?.ids], [["b"], ["a"]])
        await pdf.change(.documentInkRemove, ["ids": ["a", "b"]])
        XCTAssertTrue(ink(pdf) == nil && ink(pdf, page: 2) == nil)
    }

    /// The marker's strokes written after the pen's go under them all the same: the graphite is not made lighter.
    func testTheHighlighterComesUnderThePen() async throws {
        let (pdf, _) = try await opened()
        await pdf.change(.documentInkAdd, ["strokes": [try line("pen", y: 100).fields]])
        let context = try XCTUnwrap(CGContext(data: nil, width: 1_000, height: 400, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        func darkest() throws -> UInt8 {
            context.setFillColor(UIColor.white.cgColor)
            context.fill(Self.box)
            ink(pdf)?.draw(Self.box, in: context)
            return try XCTUnwrap(PdfAhead.grey(try XCTUnwrap(context.makeImage()))?.min())
        }
        let alone = try darkest()
        await pdf.change(.documentInkAdd, ["strokes": [try line("marker", "highlighter", y: 100).fields]])
        XCTAssertLessThanOrEqual(try darkest(), alone)
    }

    /// The pages on the screen, 834 by 1194, with a line on the first, `turn` degrees turned.
    private func onScreen(turn: Int = 0) async throws -> (view: BarPdfView, pdf: PdfController, over: PdfInkView, keep: [Any]) {
        let (pdf, _) = try await opened(turn: turn)
        let page = try XCTUnwrap(pdf.document?.page(at: 0))
        XCTAssertEqual(page.rotation, turn)
        await pdf.change(.documentInkAdd, ["strokes": [try line("a", y: 100).fields]])
        let view = BarPdfView(), pages = PdfPages.Coordinator(controller: pdf)
        view.pageOverlayViewProvider = pdf.inkPages
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page))
        view.document = pdf.document
        pages.watch(view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 834, height: 1_194))
        view.frame = window.bounds
        window.addSubview(view)
        window.isHidden = false
        addTeardownBlock { @MainActor in window.isHidden = true }
        view.layoutIfNeeded()
        await comes { pdf.inkPages.view(over: page)?.tiles.isEmpty == false }
        return (view, pdf, try XCTUnwrap(pdf.inkPages.view(over: page)), [window, pages])
    }

    private func comes(_ holds: () -> Bool, _ said: @autoclosure () -> String = "", line: UInt = #line) async {
        for _ in 0..<150 where !holds() { try? await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(holds(), said(), line: line)
    }

    /// A pixel of the strokes' pictures becomes one of the screen's, and stays so.
    private func comesSharp(_ over: PdfInkView, in view: BarPdfView, _ place: String, line: UInt = #line) async {
        func isSharp() -> Bool { (try? stretch(over, in: view)).map { abs($0 - 1) < 0.02 } == true }
        func said() -> String {
            let tile = over.tiles.first
            return "\(place): stretched \(String(describing: try? stretch(over, in: view))), \(over.tiles.count) tiles of \(tile?.frame ?? .null)"
                + " at \(tile?.contentScaleFactor ?? 0), the view \(over.bounds), the pages at \(view.scaleFactor)"
        }
        await comes(isSharp, said(), line: line)
        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(isSharp(), "later, \(said())", line: line)
    }

    /// Whether a picture of the strokes alone has any within 4 points of the place.
    private func isDrawn(_ picture: UIImage, at point: CGPoint) throws -> Bool {
        let place = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let part = UIGraphicsImageRenderer(size: place.size, format: format).image { renderer in
            UIColor.white.setFill()
            renderer.fill(CGRect(origin: .zero, size: place.size))
            picture.draw(at: CGPoint(x: -place.minX, y: -place.minY))
        }
        return try XCTUnwrap(PdfAhead.grey(try XCTUnwrap(part.cgImage))).contains { $0 < 200 }
    }

    /// E-pdf-61 on a page zoomed in: only what is seen of it is drawn, however much of it has ink, and the rest as it is scrolled to.
    func testZoomedInOnlyWhatIsSeenHasAPicture() async throws {
        let (view, pdf, over, keep) = try await onScreen()
        let lines = try (1...15).map { try line("pen\($0)", y: CGFloat($0 * 25)).fields }
        await pdf.change(.documentInkAdd, ["strokes": lines])
        view.maxScaleFactor = max(view.maxScaleFactor, view.scaleFactor * 4)
        view.scaleFactor *= 4
        view.layoutIfNeeded()
        await comesSharp(over, in: view, "zoomed in")
        let scroll = try XCTUnwrap(view.scroll)
        func shown() -> [PdfInkView.Tile] { over.tiles.filter { !$0.isHidden } }
        func seen() -> [PdfInkView.Tile] { over.tiles.filter { $0.inked && $0.frame.intersects(over.convert(scroll.bounds, from: scroll)) } }
        XCTAssertLessThan(shown().count, over.tiles.filter(\.inked).count, "\(over.tiles.count) tiles")
        for x in [0, 0.5, 1] as [CGFloat] {
            scroll.contentOffset = CGPoint(x: x * (scroll.contentSize.width - scroll.bounds.width), y: scroll.contentOffset.y)
            XCTAssertTrue(seen().allSatisfy { !$0.isHidden }, "\(x)")
        }
        XCTAssertLessThan(shown().count, over.tiles.filter(\.inked).count, "what was left behind has none again")
        withExtendedLifetime(keep) {}
    }

    /// The pixels of the screen that one of a tile's covers.
    private func stretch(_ over: PdfInkView, in view: BarPdfView) throws -> CGFloat {
        let tile = try XCTUnwrap(over.tiles.first)
        return tile.convert(CGRect(x: 0, y: 0, width: 100, height: 100), to: view).width / 100 * view.traitCollection.displayScale / tile.contentScaleFactor
    }

    /// A stroke lies where it was written, on a page turned too, and is as sharp as the screen, zoomed in too.
    func testAStrokeLiesInItsPlaceAndIsAsSharpAsTheScreenAtAnyZoom() async throws {
        for turn in [0, 90, 180, 270] {
            let (view, pdf, over, keep) = try await onScreen(turn: turn)
            let page = try XCTUnwrap(pdf.document?.page(at: 0))
            for zoom in [1, 3] as [CGFloat] {
                let wanted = view.scaleFactor * zoom
                view.maxScaleFactor = max(view.maxScaleFactor, wanted)
                view.scaleFactor = wanted
                view.layoutIfNeeded()
                await comesSharp(over, in: view, "\(turn), \(zoom)")
                for point in [CGPoint(x: 300, y: 100), CGPoint(x: 700, y: 350)] {
                    let mine = over.convert(point.applying(page.under(over.bounds.size)), to: view), theirs = view.convert(point, from: page)
                    XCTAssertEqual(mine.x, theirs.x, accuracy: 1, "\(turn), \(zoom)")
                    XCTAssertEqual(mine.y, theirs.y, accuracy: 1, "\(turn), \(zoom)")
                }
                let shown = UIGraphicsImageRenderer(size: over.bounds.size).image { over.layer.render(in: $0.cgContext) }
                XCTAssertTrue(try isDrawn(shown, at: CGPoint(x: 500, y: 100).applying(page.under(over.bounds.size))) || zoom > 1, "\(turn): the line is there")
            }
            withExtendedLifetime(keep) {}
        }
    }

    /// A page's picture is turned with it (`PdfHalves`), so the strokes drawn into it are too.
    func testOnAPagesPictureAStrokeIsTurnedWithThePage() async throws {
        for (turn, place) in [0: (0.3, 0.75), 90: (0.25, 0.3), 180: (0.7, 0.25), 270: (0.75, 0.7)] {
            let (pdf, _) = try await opened(turn: turn)
            let page = try XCTUnwrap(pdf.document?.page(at: 0))
            let shown = CGPoint(x: 300, y: 100).applying(page.shown(in: CGSize(width: 1, height: 1)))
            XCTAssertEqual(shown.x, place.0, accuracy: 0.001, "\(turn)")
            XCTAssertEqual(shown.y, place.1, accuracy: 0.001, "\(turn)")
        }
    }

    /// The app closed by force right after a stroke has it in the piece's file: nobody asked for the file, nor left the piece.
    func testAStrokeIsInThePiecesFileWithNobodyLeavingThePiece() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("Scan.motiff.json")
        let (pdf, piece) = try await opened(file: file)
        PieceFileKeeper.shared.keep(piece)
        await pdf.change(.documentInkAdd, ["strokes": [try line("kept", y: 100).fields]])
        for _ in 0..<250 where !FileManager.default.fileExists(atPath: file.path) { try await Task.sleep(for: .milliseconds(20)) }

        let again = try await OpenPiece.open(fileName: file.lastPathComponent, data: Data(contentsOf: file), language: "ru").get()
        defer { _ = MusicCore.close(piece: again.id) }
        let read = PdfController()
        await read.load(piece: again.id, text: UIText.of("ru"))
        XCTAssertEqual(read.strokes.map(\.id), ["kept"])
        XCTAssertEqual(ink(read)?.ids, ["kept"])
    }
}
