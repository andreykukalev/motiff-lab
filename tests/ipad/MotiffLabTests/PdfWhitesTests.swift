import PDFKit
import XCTest
@testable import MotiffLab

/// Beside a panel, the iPad upright, a PDF's page goes past the room's edges with its white sides, so its print stays as large as
/// it can (kit rules, «Рядом с боковой панелью», PD-13).
@MainActor
final class PdfWhitesTests: XCTestCase {
    private let a4 = CGSize(width: 595, height: 842)
    private let margins = UIEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)

    /// A PDF of A4 pages, each with a black block from `left` to `right` across, or with nothing.
    private func printed(_ blocks: [(left: CGFloat, right: CGFloat)?]) throws -> PDFDocument {
        let data = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: a4)).pdfData { context in
            for block in blocks {
                context.beginPage()
                guard let block else { continue }
                UIColor.black.setFill()
                context.fill(CGRect(x: block.left, y: 100, width: block.right - block.left, height: 600))
            }
        }
        return try XCTUnwrap(PDFDocument(data: data))
    }

    private func whites(_ blocks: [(left: CGFloat, right: CGFloat)?]) async throws -> CGFloat {
        let pictures = try XCTUnwrap(PdfPictures(try printed(blocks)))
        return await pictures.whites()
    }

    func testTheWhiteIsTheNarrowestSideOfAnyPageWithPrintOnIt() async throws {
        let one = try await whites([(60, 535)])
        XCTAssertEqual(one, 60 / 595, accuracy: 0.01)
        let three = try await whites([(60, 535), nil, (90, 565)])
        XCTAssertEqual(three, 30 / 595, accuracy: 0.01, "the right side of the third; an empty page says nothing")
        let toTheEdge = try await whites([(60, 535), (0, 535)])
        XCTAssertEqual(toTheEdge, 0, "a scan with a dark edge")
        let empty = try await whites([nil])
        XCTAssertEqual(empty, 0)
    }

    func testAPageGrowsUntilItsPrintReachesAcrossTheRoomAndNoHigherThanIt() {
        let upright = CGSize(width: 514, height: 1_000)
        let whole = (upright.width - 16) / a4.width
        let grown = PdfWhites.grown(whole: whole, page: a4, room: upright, margins: margins, white: 0.1)
        XCTAssertEqual(a4.width * whole * grown * 0.8, upright.width - 2 * PdfWhites.gap, accuracy: 0.01, "the print, a gap from each edge")
        XCTAssertEqual(PdfWhites.grown(whole: whole, page: a4, room: upright, margins: margins, white: 0), 1, "no white to spare")
        XCTAssertEqual(PdfWhites.grown(whole: 514 / 595, page: a4, room: upright, margins: margins, white: 0.01), 1, "never smaller than whole")
        let low = CGSize(width: 514, height: 760)
        let higher = PdfWhites.grown(whole: whole, page: a4, room: low, margins: margins, white: 0.2)
        XCTAssertGreaterThan(higher, 1)
        XCTAssertLessThanOrEqual((a4.height + 16) * whole * higher, low.height + 0.01, "never higher than the room, with what PDFKit lays round it")
        let large = PdfWhites.grown(whole: 656 / 611, page: a4, room: CGSize(width: 656, height: 1_090), margins: margins, white: 0.1)
        XCTAssertLessThanOrEqual((a4.height + 16) * 656 / 611 * large, 1_090.01, "at a zoom above 1 too: a key turns, not scrolls")
        XCTAssertEqual(PdfWhites.grown(whole: 700 / 858, page: a4, room: CGSize(width: 800, height: 700), margins: margins, white: 0.2), 1, "whole by its height")
    }

    /// The pages in PDFKit's own view: larger while the panel stands beside them, their middle in the room's, whole without it.
    func testOnTheScreenThePageIsLargerOnlyBesideThePanel() async throws {
        let view = BarPdfView()
        view.displaysPageBreaks = true
        view.pageBreakMargins = margins
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page))
        view.document = try printed([(60, 535), (60, 535)])
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 834, height: 1_000))
        defer { window.isHidden = true }
        view.frame = window.bounds
        window.addSubview(view)
        window.isHidden = false
        view.showView(1)
        view.layoutIfNeeded()
        try await until { view.scroll.map { $0.contentSize.width > 0 } == true && view.alpha == 1 }
        let alone = view.scaleFactor
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page), beside: true, white: 0.1)
        view.frame.size.width = 834 - PolkaSize.panelWidth
        view.layoutIfNeeded()
        let page = try XCTUnwrap(view.document?.page(at: 0))
        let shown = { view.convert(page.bounds(for: view.displayBox), from: page) }
        try await until { shown().width > view.bounds.width }
        XCTAssertEqual(shown().width * 0.8, view.bounds.width - 2 * PdfWhites.gap, accuracy: 1)
        try await until { abs(shown().midX - view.bounds.midX) < 1.5 }
        XCTAssertFalse(view.zoomed, "it is the size chosen: a swipe turns it")
        let scroll = try XCTUnwrap(view.scroll)
        try await until { abs(scroll.contentInset.left + (scroll.contentSize.width - scroll.bounds.width) / 2) < 1 }
        XCTAssertLessThan(scroll.contentInset.left, 0, "a finger across takes it nowhere")
        let grown = view.scaleFactor
        view.scaleFactor = grown * 0.9
        view.holdMiddle()
        XCTAssertEqual(scroll.contentInset.left, 0, "pinched smaller, all of it is reached")
        view.scaleFactor = grown * 1.5
        view.holdMiddle()
        XCTAssertEqual(scroll.contentInset.left, 0, "and pinched larger")
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page), beside: true, white: 0.05)
        XCTAssertTrue(view.zoomed, "the white read while the page is enlarged leaves it as it is held")
        view.showView(1)
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page), beside: false, white: 0.1)
        view.frame = window.bounds
        view.layoutIfNeeded()
        try await until { abs(view.scaleFactor - alone) < 0.01 }
        try await until { scroll.contentInset.left == 0 }
    }

    private func until(line: UInt = #line, _ holds: () -> Bool) async throws {
        for _ in 0..<500 where !holds() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(holds(), line: line)
    }
}
