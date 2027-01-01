import PDFKit
import XCTest

@testable import MotiffLab

/// How a PDF's pages show, chosen in its «Ещё» (canvas PD-06, PD-11): kept on this iPad apart from the notes' choices, one
/// page or two for each shape of the screen, the next page's top ahead, the page enlarged and the pages as one scroll.
@MainActor
final class PdfViewSettingsTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        UserDefaults(suiteName: "pdf-view-\(UUID().uuidString)")!
    }

    func testEachChoiceIsKeptOnTheDeviceApartFromTheNotes() {
        let defaults = freshDefaults()
        let model = PdfViewModel(defaults: defaults)
        XCTAssertEqual(model.settings, PdfViewSettings(), "two pages across, one upright, turned whole, at 100 %")
        model.choose(two: false, landscape: true)
        model.choose(two: true, landscape: false)
        model.choose(.scroll)
        model.choose(ahead: true)
        model.resize(by: 3)
        let kept = PdfViewSettings.saved(in: defaults)
        XCTAssertEqual(kept, PdfViewSettings(turning: .scroll, twoUpright: true, twoAcross: false, ahead: true, percent: 130))
        XCTAssertEqual(kept.shown(landscape: true).size, .page)
        XCTAssertEqual(kept.shown(landscape: false).size, .two)
        XCTAssertEqual(PageViewSettings.saved(in: defaults), PageViewSettings(), "the notes' own choices stay")
        defaults.set(135_000, forKey: PdfViewSettings.percentKey)
        defaults.set("book", forKey: PdfViewSettings.turningKey)
        XCTAssertEqual(PdfViewSettings.saved(in: defaults).percent, 100, "not one it offers")
        XCTAssertEqual(PdfViewSettings.saved(in: defaults).turning, .pages)
    }

    func testThePageIsNeverSmallerThanWholeNorLargerThanTwice() {
        let model = PdfViewModel(defaults: freshDefaults())
        model.resize(by: -1)
        XCTAssertEqual(model.settings.percent, 100)
        model.resize(by: 20)
        XCTAssertEqual(model.settings.percent, 200)
        XCTAssertEqual(model.settings.enlarged, 2)
    }

    /// Kit rules, «Узко»: half and a third of the screen have one page, the smallest whole iPad may have two.
    func testANarrowWindowHasOnePage() {
        XCTAssertTrue(PdfViewSettings.narrow(590))
        XCTAssertTrue(PdfViewSettings.narrow(375))
        XCTAssertFalse(PdfViewSettings.narrow(744))
        XCTAssertEqual(PdfViewSettings(twoUpright: true).shown(landscape: false, alone: true).size, .page)
    }

    /// «Лентой» with two to a row: the rows begin at odd pages, and the page chosen brings its row.
    func testTheRowsOfTheScroll() {
        XCTAssertEqual(PdfTurn.row(of: 4, across: 2, count: 5), 3...4)
        XCTAssertEqual(PdfTurn.row(of: 5, across: 2, count: 5), 5...5)
        XCTAssertEqual(PdfTurn.row(of: 4, across: 1, count: 5), 4...4)
        XCTAssertEqual(PolkaPdfSession.landing(on: 30, shown: 1...2, count: 48, rows: 2), 29...30)
        XCTAssertEqual(PolkaPdfSession.landing(on: 5, shown: 1...2, count: 5, rows: 2), 5...5)
    }

    /// PD-11: with the start of page 2 over page 1, «1–2», the arrow back leads to page 1 and the arrow forward to page 2.
    func testWithTheNextPagesTopAheadTheArrowsLeadToBothPages() async throws {
        XCTAssertEqual(PolkaPdfSession.next(forward: true, first: 1, last: 2, count: 5, ahead: true), 2)
        XCTAssertEqual(PolkaPdfSession.next(forward: false, first: 1, last: 2, count: 5, ahead: true), 1)
        let pdf = PdfController()
        let (view, window) = try await laidOut(pdf, PdfViewSettings(ahead: true).shown(landscape: false))
        defer { window.isHidden = true }
        XCTAssertEqual(pdf.inView, 1...1)
        pdf.turn(1, whole: true)
        XCTAssertTrue(pdf.ahead)
        XCTAssertEqual(pdf.inView, 1...2)
        XCTAssertEqual(pdf.inWhole, 1...1)
        pdf.turn(-1, whole: true)
        XCTAssertFalse(pdf.ahead)
        XCTAssertEqual(pdf.inView, 1...1)
        pdf.turn(1, whole: true)
        pdf.turn(1, whole: true)
        XCTAssertEqual(view.first, 2)
        view.layoutIfNeeded()
        try await settled { pdf.inView == 2...2 }
        pdf.turn(1, whole: true)
        view.apply(PdfViewSettings().shown(landscape: false))
        view.layoutIfNeeded()
        try await settled { pdf.inView == 2...2 }
        XCTAssertFalse(pdf.ahead, "turned off: the page whole")
    }

    /// An enlarged page is scrolled: a pedal brings the rest of it first, an arrow the page it names; no half page ahead.
    func testAnEnlargedPageIsScrolledAndTurnsWhole() async throws {
        let pdf = PdfController()
        let (view, window) = try await laidOut(pdf, PdfViewSettings(ahead: true).shown(landscape: false))
        defer { window.isHidden = true }
        let whole = view.scaleFactor
        view.apply(PdfViewSettings(ahead: true).shown(landscape: false), enlarged: 1.5)
        view.layoutIfNeeded()
        try await settled { abs(view.scaleFactor - whole * 1.5) < 0.01 }
        XCTAssertFalse(view.zoomed, "the size chosen, not a pinch")
        XCTAssertNil(view.aheadPart())
        let scroll = try XCTUnwrap(view.scroll)
        try await settled { view.wide }
        XCTAssertFalse(pdf.pageTurns.swipes(), "a finger across moves the page")
        let middle = (scroll.contentSize.width - scroll.bounds.width) / 2
        try await settled { abs(scroll.contentOffset.x - middle) < 1 }
        pdf.turn(1)
        XCTAssertEqual(view.first, 1, "the rest of the page first")
        pdf.turn(1, whole: true)
        XCTAssertEqual(view.first, 2)
    }

    /// «Лентой»: the arrows bring the next page to the top, at the size chosen, which a new width keeps.
    func testTheScrollIsLedByPagesAtTheSizeChosen() async throws {
        let pdf = PdfController()
        let (view, window) = try await laidOut(pdf, PdfViewSettings(turning: .scroll).shown(landscape: false), enlarged: 1.2)
        defer { window.isHidden = true }
        XCTAssertEqual(pdf.rows, 1)
        try await settled { abs(view.scaleFactor - view.scaleFactorForSizeToFit * 1.2) < 0.01 }
        let scroll = try XCTUnwrap(view.scroll), third = try XCTUnwrap(view.document?.page(at: 2))
        view.rest(on: third)
        view.layoutIfNeeded()
        try await settled { abs(scroll.contentOffset.y - view.restOffset(third, at: 0, in: scroll)) < 1 }
        view.frame.size.width = 600
        view.layoutIfNeeded()
        try await settled { abs(view.scaleFactor - view.scaleFactorForSizeToFit * 1.2) < 0.01 }
        view.apply(PdfViewSettings(turning: .scroll).shown(landscape: true))
        XCTAssertEqual(pdf.rows, 2)
    }

    /// E-pdf-18: pages scrolled away from by the finger are left as by a turn, so the notes come back where they stand.
    func testAFingersScrollIsATurnOfThePages() async throws {
        let pdf = PdfController()
        let (view, window) = try await laidOut(pdf, PdfViewSettings(turning: .scroll).shown(landscape: false))
        defer { window.isHidden = true }
        view.rest(on: try XCTUnwrap(view.document?.page(at: 1)))
        view.layoutIfNeeded()
        XCTAssertFalse(pdf.turned, "brought there by the app")
        pdf.pageTurns.panned(ToldPan(.changed))
        XCTAssertFalse(pdf.turned)
        pdf.pageTurns.panned(ToldPan(.began))
        XCTAssertTrue(pdf.turned)
        view.paper.returned(.zero)
        XCTAssertFalse(pdf.turned, "a touch that slipped: the pages came back")
        let whole = PdfController()
        let (_, other) = try await laidOut(whole, PdfViewSettings().shown(landscape: false))
        defer { other.isHidden = true }
        whole.pageTurns.panned(ToldPan(.began))
        XCTAssertFalse(whole.turned, "a page that turns is only moved in its room")
    }

    /// What a touch that slipped brings back is as it was before that touch, never before an earlier one (E-pdf-18).
    func testATouchBringsBackOnlyWhatItsOwnFingerChose() {
        var pair = PdfPair()
        pair.turnedByHand()
        pair.cameBack()
        XCTAssertFalse(pair.turned)
        pair.turnedByHand()
        _ = pair.begins(with: 1, from: .page, to: .two)
        pair.cameBack()
        XCTAssertTrue(pair.turned, "laid out since: settled")
    }

    /// A page left before its half is ready turns whole; over a page of another shape none is laid.
    func testAPagesHalfIsMadeAheadOfItsTurn() async throws {
        let halves = PdfHalves(), size = CGSize(width: 595, height: 842)
        let document = try XCTUnwrap(PDFDocument(data: UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size)).pdfData { context in
            for sheet in [size, size, size, CGSize(width: 842, height: 595)] {
                context.beginPage(withBounds: CGRect(origin: .zero, size: sheet), pageInfo: [:])
                UIColor.black.setFill()
                for share in [0.1, 0.6] { context.fill(CGRect(x: 40, y: sheet.height * share, width: 500, height: sheet.height * 0.3)) }
            }
        }))
        halves.make(from: 1, of: document, over: nil, size: size, scale: 1)
        XCTAssertNil(halves.half(over: 1, size: size), "not ready yet")
        await halves.making?.value
        let half = try XCTUnwrap(halves.half(over: 1, size: size))
        XCTAssertEqual(half.line, 0.5, accuracy: 0.01)
        XCTAssertEqual(half.picture.size.height, 421, accuracy: 5)
        XCTAssertNotNil(halves.half(over: 2, size: size), "the next page's too")
        XCTAssertNil(halves.half(over: 1, size: CGSize(width: 400, height: 566)), "drawn for another size")
        halves.make(from: 3, of: document, over: nil, size: size, scale: 1)
        await halves.making?.value
        XCTAssertNil(halves.half(over: 3, size: size), "the page after it lies across")
        XCTAssertNil(halves.half(over: 1, size: size), "those behind are let go of")
    }

    /// Four A4 pages with two bands of ink each, laid out in an upright window as the PDF's screen lays them out.
    private func laidOut(_ pdf: PdfController, _ shown: PageViewSettings.Shown, enlarged: CGFloat = 1) async throws -> (BarPdfView, UIWindow) {
        let sheet = CGRect(x: 0, y: 0, width: 595, height: 842)
        let data = UIGraphicsPDFRenderer(bounds: sheet).pdfData { context in
            for _ in 0..<4 {
                context.beginPage()
                UIColor.black.setFill()
                for top in [100, 500] { context.fill(CGRect(x: 40, y: top, width: 515, height: 250)) }
            }
        }
        let view = BarPdfView()
        view.displaysPageBreaks = true
        view.pageBreakMargins = PdfPages.margins
        view.apply(shown, enlarged: enlarged)
        view.document = try XCTUnwrap(PDFDocument(data: data))
        pdf.view = view
        pdf.attachTurns(to: view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 820, height: 1_050))
        view.frame = window.bounds
        window.addSubview(view)
        window.isHidden = false
        view.rest(on: try XCTUnwrap(view.document?.page(at: 0)))
        view.layoutIfNeeded()
        try await settled { view.alpha == 1 }
        await view.halves.making?.value
        pdf.shown(first: 1, last: 1)
        return (view, window)
    }

    private func settled(line: UInt = #line, _ holds: () -> Bool) async throws {
        for _ in 0..<500 where !holds() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(holds(), line: line)
    }
}
