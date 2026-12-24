import PDFKit
import XCTest

@testable import MotiffLab

/// A PDF's pages as paper (kit rules, «Скрыть панели»; canvas PS-09, PS-14, PS-15): two of them with a line between, a
/// touch of them for the panels, no links.
@MainActor
final class PdfPaperTests: XCTestCase {
    /// The pages' view as PdfPages makes it, with `count` A4 pages.
    private func pages(_ count: Int, _ size: PageViewSettings.Size, landscape: Bool) throws -> BarPdfView {
        let view = BarPdfView()
        view.displaysPageBreaks = true
        view.pageBreakMargins = PdfPages.margins
        view.apply(PageViewSettings.Shown(turning: .pages, size: size), landscape: landscape)
        let data = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { context in
            for _ in 0..<count { context.beginPage() }
        }
        view.document = try XCTUnwrap(PDFDocument(data: data))
        return view
    }

    /// Where the view's second and third page stand in it.
    private func boxes(of view: BarPdfView) -> [CGRect] {
        [1, 2].compactMap { index in
            view.document?.page(at: index).map { view.convert($0.bounds(for: view.displayBox), from: $0) }
        }
    }

    /// Two pages whole side by side with a hair line between them, in the room between the panels and on the whole screen
    /// as the panels go; one page has none.
    func testTwoPagesStandSideBySideWithALineBetweenThemAtEverySize() async throws {
        let view = try pages(3, .two, landscape: true)
        view.showView(2)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 1_194, height: 834))
        window.addSubview(view)
        window.isHidden = false
        for height in [662, 834] as [CGFloat] {
            view.frame = CGRect(x: 0, y: 0, width: 1_194, height: height)
            view.layoutIfNeeded()
            let line = { view.divider.convert(view.divider.bounds, to: view) }
            await until {
                let pages = self.boxes(of: view)
                guard pages.count == 2, view.divider.superview != nil else { return false }
                return abs(line().midX - (pages[0].maxX + pages[1].minX) / 2) < 1 && abs(line().minY - pages[0].minY - PolkaSpace.sm) < 1
            }
            let pages = boxes(of: view)
            XCTAssertEqual(pages.count, 2)
            XCTAssertNotNil(view.divider.superview, "\(height)")
            XCTAssertLessThanOrEqual(pages[0].maxX, line().minX, "\(height)")
            XCTAssertGreaterThanOrEqual(pages[1].minX, line().maxX, "\(height)")
            XCTAssertGreaterThan(pages[0].height, height * 0.95, "as high as the room, \(height)")
            XCTAssertLessThanOrEqual(pages[0].height, height, "whole, \(height)")
        }
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page), landscape: false)
        view.layoutIfNeeded()
        await until { view.divider.superview == nil }
        XCTAssertNil(view.divider.superview, "no line beside one page")
        withExtendedLifetime(window) {}
    }

    /// A short touch of a page is the paper's; a swipe, however quick, and a hold are not.
    func testOnlyAShortTouchThatStayedInItsPlaceIsThePapers() {
        let start = CGPoint(x: 400, y: 300)
        XCTAssertTrue(PdfPaper.isTouch(from: start, to: CGPoint(x: 409, y: 300), seconds: 0.1))
        XCTAssertFalse(PdfPaper.isTouch(from: start, to: CGPoint(x: 390, y: 300), seconds: 0.1), "moved ten points")
        XCTAssertFalse(PdfPaper.isTouch(from: start, to: CGPoint(x: 360, y: 300), seconds: 0.05), "a quick swipe")
        XCTAssertFalse(PdfPaper.isTouch(from: start, to: start, seconds: PdfPaper.hold), "held")
    }

    /// Escape brings the panels back as a touch does, and is the pages' key only while they are away.
    func testEscapeIsThePagesOnlyWhileThePanelsAreAway() throws {
        let view = try pages(2, .page, landscape: false)
        let escapes = { (view.keyCommands ?? []).filter { $0.input == UIKeyCommand.inputEscape } }
        XCTAssertTrue(escapes().isEmpty)
        var touches = 0
        view.paper.touched = { touches += 1 }
        view.leaves = true
        let command = try XCTUnwrap(escapes().first)
        _ = view.perform(try XCTUnwrap(command.action), with: command)
        XCTAssertEqual(touches, 1)
    }

    /// E-pdf-9: a link on a page in view is no more than the page, so a touch of it stays in the app.
    func testAPageInViewHasNoLinks() throws {
        let view = try pages(3, .page, landscape: false)
        let page = try XCTUnwrap(view.document?.page(at: 1))
        let link = PDFAnnotation(bounds: CGRect(x: 10, y: 10, width: 100, height: 20), forType: .link, withProperties: nil)
        link.url = URL(string: "https://example.com")
        page.addAnnotation(link)
        view.showView(2)
        XCTAssertTrue(page.annotations.isEmpty)
    }
}
