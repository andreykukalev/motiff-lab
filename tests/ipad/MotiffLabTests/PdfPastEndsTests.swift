import PDFKit
import XCTest

@testable import MotiffLab

/// What a turn does at the ends of a PDF (`PdfPaging.swift`), its pages in a window, for the stack read at sight in a row.
@MainActor
final class PdfPastEndsTests: XCTestCase {
    private func shown() throws -> (PdfController, BarPdfView, UIWindow) {
        let pdf = PdfController()
        // In the app's scene: without one no pass of UIKit's lays the pages out, and they never come to rest.
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let view = BarPdfView(frame: window.bounds)
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page))
        view.document = try XCTUnwrap(PDFDocument(data: ScanSupport.scannedPdf(pages: 3)))
        pdf.view = view
        pdf.attachTurns(to: view)
        window.addSubview(view)
        window.isHidden = false
        return (pdf, view, window)
    }

    /// The piece's own first and last page, and a turn past them told, by a key too.
    func testATurnPastTheEndsOfThePdfIsTold() async throws {
        let (pdf, view, window) = try shown()
        defer { window.isHidden = true }
        var past: [Int] = []
        pdf.pageTurns.past = { past.append($0) }
        view.showView(2)
        await until { pdf.page == 2 }
        XCTAssertFalse(pdf.atEnd)
        pdf.turn(-1)
        await until { pdf.page == 1 }
        XCTAssertEqual(past, [])
        view.pageKeys.turned(-1)
        XCTAssertEqual(past, [-1])
        view.showView(3)
        await until { pdf.atEnd }
        XCTAssertTrue(pdf.atEnd, "told as the last page came to rest")
        view.pageKeys.turned(1)
        XCTAssertEqual(past, [-1, 1])
        XCTAssertEqual(view.first, 3)
        view.showView(1)
        await until { !pdf.atEnd }
        XCTAssertFalse(pdf.atEnd)
    }

    /// E-inturn-3: brought to its end, a PDF has no picture of where it was over it (review of the joins, MUST 1).
    func testBroughtToItsEndNothingOfTheFormerPlaceIsSeen() async throws {
        let (pdf, view, window) = try shown()
        defer { window.isHidden = true }
        view.showView(2)
        await until { pdf.page == 2 }
        pdf.restoreSize()
        pdf.showEnd(last: true)
        XCTAssertFalse(view.subviews.contains { $0 is PdfPassing })
        await until { pdf.atEnd }
        XCTAssertEqual(view.first, 3)
    }

    /// A PDF that cannot be read stops nobody on the way through the stack.
    func testATurnOnAPdfThatCannotBeReadIsPastIt() {
        let pdf = PdfController()
        var past: [Int] = []
        pdf.pageTurns.past = { past.append($0) }
        pdf.turn(1)
        pdf.turn(-1)
        XCTAssertEqual(past, [1, -1])
    }
}
