import PDFKit
import XCTest

@testable import MotiffLab

/// What a turn does at the ends of a PDF (`PdfPaging.swift`).
@MainActor
final class PdfPastEndsTests: XCTestCase {
    /// The stack read at sight in a row: the piece's own first and last page, and a turn past them told, by a key too.
    func testATurnPastTheEndsOfThePdfIsTold() throws {
        let pdf = PdfController()
        let view = BarPdfView(frame: CGRect(x: 0, y: 0, width: 820, height: 1050))
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page))
        view.document = try XCTUnwrap(PDFDocument(data: ScanSupport.scannedPdf(pages: 3)))
        pdf.view = view
        pdf.attachTurns(to: view)
        var past: [Int] = []
        pdf.pageTurns.past = { past.append($0) }
        view.showView(2)
        pdf.turn(-1)
        XCTAssertEqual([view.first, past.count], [1, 0])
        XCTAssertFalse(pdf.atEnd)
        view.pageKeys.turned(-1)
        XCTAssertEqual([view.first, past.count], [1, 1])
        view.showView(3)
        XCTAssertTrue(pdf.atEnd)
        view.pageKeys.turned(1)
        XCTAssertEqual(past, [-1, 1])
        XCTAssertEqual(view.first, 3)
    }
}
