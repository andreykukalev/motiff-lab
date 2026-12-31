import PDFKit
import XCTest

@testable import MotiffLab

/// The strokes as PDFKit draws them with a page (InkMark, PdfController.markPages, markInk): E-pdf-61, the app that hung after long
/// strokes were rubbed out on a PDF, every one of their pieces an annotation, all made anew at every move.
@MainActor
final class PdfMarksTests: XCTestCase {
    private static let box = CGRect(x: 0, y: 0, width: 1_000, height: 400)

    /// A PDF of three pages, 1000 by 400, with its pen and no view.
    private func opened(file: URL? = nil) async throws -> (pdf: PdfController, piece: OpenPiece) {
        var piece = try await OpenPiece.open(fileName: "Scan.pdf", data: ScanSupport.scannedPdf(pages: 3), language: "ru").get()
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

    private func marks(_ pdf: PdfController, page: Int = 1) -> [InkMark] {
        pdf.document?.page(at: page - 1)?.annotations.compactMap { $0 as? InkMark } ?? []
    }

    /// Whether the page as PDFKit draws it has ink within 3 points of the place.
    private func isInked(_ pdf: PdfController, x: Int, y: Int) throws -> Bool {
        let page = try XCTUnwrap(pdf.document?.page(at: 0)), size = Self.box.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let picture = UIGraphicsImageRenderer(size: size, format: format).image { page.thumbnail(of: size, for: .cropBox).draw(in: $0.format.bounds) }
        let image = try XCTUnwrap(picture.cgImage), grey = try XCTUnwrap(PdfAhead.grey(image))
        return (400 - y - 3...400 - y + 3).contains { grey[$0 * image.width + x] < 160 }
    }

    func testAPageHasTwoMarksHoweverManyStrokesAndPiecesThereAre() async throws {
        let (pdf, _) = try await opened()
        let lines = try (1...12).map { try line("pen\($0)", y: CGFloat($0 * 25)) } + [try line("marker", "highlighter", y: 350)]
        for stroke in lines { await pdf.change(.documentInkAdd, ["strokes": [stroke.fields]]) }
        XCTAssertEqual(marks(pdf).count, 2)
        XCTAssertEqual(marks(pdf).first?.bounds.midY ?? 0, 350, accuracy: 1, "the highlighter's layer lies under the pen's")
        XCTAssertTrue(try isInked(pdf, x: 500, y: 100))

        // The eraser goes up through every line of the pen's, ten times: 132 pieces.
        var eraser = PageEraser(page: 1, box: Self.box, reach: 5)
        pdf.shown = { eraser.shown($0) }
        let marker = marks(pdf)[0]
        for x in stride(from: 320, through: 680, by: 40) {
            _ = eraser.move(to: [CGPoint(x: x, y: 8), CGPoint(x: x, y: 320)], over: pdf.strokes)
            pdf.markInk(on: 1)
            XCTAssertEqual(marks(pdf).count, 2)
            _ = eraser.move(to: [CGPoint(x: 20, y: 320), CGPoint(x: 20, y: 8)], over: pdf.strokes)
        }
        XCTAssertGreaterThan(eraser.shown(pdf.strokes).count, 100)
        XCTAssertTrue(marks(pdf)[0] === marker, "what the eraser missed is not made anew")
        XCTAssertFalse(try isInked(pdf, x: 520, y: 100), "rubbed out")
        XCTAssertTrue(try isInked(pdf, x: 500, y: 100), "a piece left between two passes")
    }

    func testAStrokeOnOnePageLeavesTheMarksOfTheOthersAsTheyAre() async throws {
        let (pdf, _) = try await opened()
        await pdf.change(.documentInkAdd, ["strokes": [try line("a", y: 100, page: 2).fields]])
        let mark = try XCTUnwrap(marks(pdf, page: 2).first)
        await pdf.change(.documentInkAdd, ["strokes": [try line("b", y: 100).fields]])
        XCTAssertEqual(marks(pdf).count, 1)
        XCTAssertTrue(marks(pdf, page: 2).first === mark)
        await pdf.change(.documentInkRemove, ["ids": ["a", "b"]])
        XCTAssertTrue(marks(pdf).isEmpty && marks(pdf, page: 2).isEmpty)
    }

    /// The marker's strokes written after the pen's go under them all the same.
    func testTheHighlighterComesUnderThePen() async throws {
        let (pdf, _) = try await opened()
        await pdf.change(.documentInkAdd, ["strokes": [try line("pen", y: 100).fields]])
        await pdf.change(.documentInkAdd, ["strokes": [try line("marker", "highlighter", y: 350).fields]])
        XCTAssertEqual(marks(pdf).map { $0.bounds.midY.rounded() }, [350, 100])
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
        XCTAssertEqual(marks(read).count, 1)
    }
}
