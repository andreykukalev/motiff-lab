import PDFKit
import XCTest

@testable import MotiffLab

/// «Вид страницы» on a PDF's pages (ADR 0036 section 3, spec score-reading §4, v1.7 e-4): the notes' rules and the same
/// choice, turned by the same keys and gestures; «Лентой» the continuous document of before.
@MainActor
final class PdfPagingTests: XCTestCase {
    private func pages(_ count: Int, landscape: Bool, _ shown: PageViewSettings.Shown) throws -> BarPdfView {
        let view = BarPdfView(frame: landscape ? CGRect(x: 0, y: 0, width: 1180, height: 700) : CGRect(x: 0, y: 0, width: 820, height: 1050))
        view.apply(shown, landscape: landscape)
        view.document = try XCTUnwrap(PDFDocument(data: ScanSupport.scannedPdf(pages: count)))
        return view
    }

    func testPagesShowOneViewAtATimeAndContinuousIsTheDocumentOfBefore() {
        XCTAssertEqual(PdfTurn.mode(.page, landscape: false), .singlePage)
        XCTAssertEqual(PdfTurn.mode(.width, landscape: true), .singlePage)
        XCTAssertEqual(PdfTurn.mode(.two, landscape: true), .twoUp)
        XCTAssertEqual(PdfTurn.mode(nil, landscape: false), .singlePageContinuous, "«Лентой» in portrait: one column")
        XCTAssertEqual(PdfTurn.mode(nil, landscape: true), .twoUpContinuous, "«Лентой» in landscape: two to a row, as before")
    }

    /// The cases both copies of the rules answer alike (tests/contracts/page-turn.json, also run by
    /// tests/shared/page-turn.test.mjs against the notes' page-turn.ts), each in page-turn.ts's order of arguments.
    func testTheSharedCaseTableAnswersAsTheNotesRulesDo() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/page-turn.json")
        let table = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any], url.path)
        let cases = try XCTUnwrap(table["cases"] as? [[String: Any]])
        XCTAssertEqual(Set(cases.compactMap { $0["fn"] as? String }), ["pagesPerView", "viewStart", "turnedTo", "viewPages", "edgeTurn", "withinView"])
        for entry in cases {
            let fn = try XCTUnwrap(entry["fn"] as? String)
            let args = try XCTUnwrap(entry["args"] as? [Any])
            let name = "\(fn)\(args)"
            let number = { (index: Int) throws -> NSNumber in try XCTUnwrap(args[index] as? NSNumber, name) }
            let size = { (index: Int) throws -> PageViewSettings.Size in
                try XCTUnwrap((args[index] as? String).flatMap(PageViewSettings.Size.init(rawValue:)), name)
            }
            let expected = entry["expect"] as? [String: NSNumber]
            let answer = (entry["expect"] as? NSNumber)?.intValue
            switch fn {
            case "pagesPerView":
                XCTAssertEqual(try PdfTurn.perView(size(0), count: number(1).intValue), answer, name)
            case "viewStart":
                XCTAssertEqual(try PdfTurn.viewStart(number(0).intValue, count: number(1).intValue, size: size(2)), answer, name)
            case "turnedTo":
                XCTAssertEqual(try PdfTurn.turnedTo(number(0).intValue, by: number(1).intValue, count: number(2).intValue, size: size(3)), answer, name)
            case "viewPages":
                let shown = try PdfTurn.viewPages(number(0).intValue, count: number(1).intValue, size: size(2))
                XCTAssertEqual([shown.first, shown.last], [expected?["first"]?.intValue, expected?["last"]?.intValue], name)
            case "edgeTurn":
                let x = try CGFloat(number(0).doubleValue)
                let width = try CGFloat(number(1).doubleValue)
                let zone = try CGFloat(number(2).doubleValue)
                XCTAssertEqual(PageTurnGestures.edgeTurn(x, width: width, zone: zone), answer, name)
            case "withinView":
                let step = try PdfTurn.within(
                    top: CGFloat(number(0).doubleValue), room: CGFloat(number(1).doubleValue),
                    end: CGFloat(number(2).doubleValue), by: number(3).intValue
                )
                XCTAssertEqual(step.turn, expected?["turn"]?.intValue, name)
                XCTAssertEqual(Double(step.top), expected?["top"]?.doubleValue, name)
            default:
                XCTFail("\(name): a rule the PDF does not keep")
            }
        }
    }

    /// Answer 3а on PDFKit: the pair at an even page is a book's pair, so the pairs slide one page at a time.
    func testTwoSideBySideSlideAsPdfKitsPairs() {
        XCTAssertFalse(PdfTurn.asBook(1), "1–2, 3–4: PDFKit's pairs from the first page")
        XCTAssertTrue(PdfTurn.asBook(2), "2–3: a book's pair")
    }

    /// Spec §4.2: «По ширине» across the room, read from PDFKit's own whole fit, which takes twice the page-break margins
    /// round a page (the numbers of a run on the simulator: an A4 page whole in 1180 × 700 with PDFKit's margins, 0.813).
    func testByWidthIsReadFromPdfKitsWholeFit() {
        let a4 = CGSize(width: 595, height: 842)
        let margins = UIEdgeInsets(top: 4.75, left: 4, bottom: 4.75, right: 4)
        let landscape = CGSize(width: 1_180, height: 700)
        let whole: CGFloat = 700 / (842 + 2 * 9.5)
        XCTAssertEqual(
            PdfTurn.widthFit(whole: whole, page: a4, room: landscape, margins: margins), CGFloat(1_180) / (595 + 2 * 8), accuracy: 0.0001,
            "the margins across as many times as up and down"
        )
        let byWidth: CGFloat = 820 / (595 + 2 * 8)
        let tall = CGSize(width: 820, height: 2_000)
        XCTAssertEqual(PdfTurn.widthFit(whole: byWidth, page: a4, room: tall, margins: margins), byWidth, accuracy: 0.0001, "whole by its width: the same")
        XCTAssertEqual(PdfTurn.widthFit(whole: 1, page: a4, room: landscape, margins: .zero), CGFloat(1_180) / 595, accuracy: 0.0001, "no margins")
        XCTAssertEqual(PdfTurn.widthFit(whole: 0, page: a4, room: landscape, margins: margins), 0, "nothing laid out yet")
        XCTAssertEqual(PdfTurn.shown(a4, rotation: 90), CGSize(width: 842, height: 595), "turned a quarter: its height across")
        XCTAssertEqual(PdfTurn.shown(a4, rotation: -180), a4)
    }

    func testTheEdgeZoneIsTheKitsTouchSize() {
        XCTAssertEqual(PageTurnGestures.edgeTurn(CGFloat.ds("h-touch") - 1, width: 834), -1, "the zone is the kit's h-touch, as on the notes")
        XCTAssertEqual(PageTurnGestures.edgeTurn(CGFloat.ds("h-touch") + 1, width: 834), 0)
    }

    /// A PDF of A4 pages, as most printed scores are.
    private func a4(_ count: Int) throws -> PDFDocument {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842))
        let data = renderer.pdfData { context in
            for _ in 0..<count { context.beginPage() }
        }
        return try XCTUnwrap(PDFDocument(data: data))
    }

    /// The pages' view as PdfPages makes it (no size yet), resting on `page`, then laid out in a window `frame` big and
    /// placed (a turn of the main queue after the layout).
    private func laidOut(_ size: PageViewSettings.Size, landscape: Bool, at page: Int, _ frame: CGRect) async throws -> (BarPdfView, UIWindow) {
        let view = BarPdfView()
        // PdfPages' page breaks: a page rests below its margin, the gap below the top strip.
        view.displaysPageBreaks = true
        let margin = CGFloat.ds("s-4")
        view.pageBreakMargins = UIEdgeInsets(top: margin, left: margin, bottom: margin, right: margin)
        view.apply(PageViewSettings.Shown(turning: .pages, size: size), landscape: landscape)
        view.document = try a4(3)
        view.showView(page)
        let window = UIWindow(frame: frame)
        view.frame = window.bounds
        window.addSubview(view)
        window.isHidden = false
        view.layoutIfNeeded()
        // Placed on a later turn of the main queue: shown once placed (`holdUntilPlaced`).
        try await until("the view placed") { view.alpha == 1 }
        return (view, window)
    }

    /// Waits for `condition`, polled, failing after `timeout`: the view is placed a turn of the main queue after its
    /// layout, however loaded the machine.
    private func until(_ what: @autoclosure () -> String, timeout: TimeInterval = 10, _ condition: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            guard Date() < deadline else {
                XCTFail("timed out: \(what())")
                return
            }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    /// Review e-4 1: opening (or back from the notes) in «По ширине» the view is fitted once it has the room's size, not
    /// before, when it had none: the page across the room, all of its width in view.
    func testByWidthIsFittedOnceTheViewHasTheRoomsSize() async throws {
        let (view, window) = try await laidOut(.width, landscape: false, at: 1, CGRect(x: 0, y: 0, width: 820, height: 1_050))
        let page = try XCTUnwrap(view.document?.page(at: 0))
        let wanted = view.fitted
        XCTAssertGreaterThan(wanted, view.scaleFactorForSizeToFit + 0.01, "in portrait an A4 page whole is fitted by its height")
        try await until("fitted across, \(view.scaleFactor) for \(wanted)") { abs(view.scaleFactor - wanted) < 0.001 }
        XCTAssertFalse(view.zoomed, "the chosen size")
        let box = view.convert(page.bounds(for: view.displayBox), from: page)
        XCTAssertGreaterThanOrEqual(box.minX, -1, "its left in view")
        XCTAssertLessThanOrEqual(box.maxX, view.bounds.width + 1, "its right in view")
        withExtendedLifetime(window) {}
    }

    /// Spec §4.2: «Страница» in landscape shows the page whole, by its height.
    func testAPageInLandscapeShowsWhole() async throws {
        let (view, window) = try await laidOut(.page, landscape: true, at: 2, CGRect(x: 0, y: 0, width: 1_180, height: 700))
        let page = try XCTUnwrap(view.document?.page(at: 1))
        let box = view.convert(page.bounds(for: view.displayBox), from: page)
        XCTAssertGreaterThanOrEqual(box.minY, -1, "its top in view")
        XCTAssertLessThanOrEqual(box.maxY, view.bounds.height + 1, "its foot in view")
        XCTAssertLessThan(box.width, view.bounds.width, "fitted by its height")
        withExtendedLifetime(window) {}
    }

    /// Review e-4 2 and E-score-10: «back» at the top of a page taller than the room shows the end of the one before, and
    /// «forward» scrolls to its end before it turns.
    func testByWidthTurnsFromWhereThePageRests() async throws {
        let (view, window) = try await laidOut(.width, landscape: false, at: 2, CGRect(x: 0, y: 0, width: 820, height: 1_050))
        let scroll = try XCTUnwrap(view.scroll)
        let one = try XCTUnwrap(view.document?.page(at: 0))
        let rests = { (fraction: CGFloat) in abs(scroll.contentOffset.y - view.restOffset(one, at: fraction, in: scroll)) < 0.5 }
        let at = { "at \(scroll.contentOffset.y), resting at \(view.restOffset(one, at: 0, in: scroll))–\(view.restOffset(one, at: 1, in: scroll))" }
        view.turn(-1)
        XCTAssertEqual(view.first, 1, "back at the top of page 2: page 1")
        // A test's window has no scene, so no pass of UIKit's lays it out: laid out here, as the next pass on screen does.
        view.layoutIfNeeded()
        try await until("page 1 at its end, \(at())") { rests(1) }
        view.showView(1)
        view.layoutIfNeeded()
        try await until("page 1 at its top, \(at())") { rests(0) }
        let top = scroll.contentOffset.y
        view.turn(1)
        XCTAssertEqual(view.first, 1, "forward first shows the rest of page 1")
        XCTAssertGreaterThan(scroll.contentOffset.y, top)
        view.turn(1)
        XCTAssertEqual(view.first, 2, "then the top of page 2")
        withExtendedLifetime(window) {}
    }

    /// PDFKit's least zoom is its whole fit and stays its own: «Страница» is that fit, «По ширине» above it, so nothing is
    /// lowered while the pages turn and «Лентой» zooms out as far as before.
    func testNoChosenSizeIsBelowPdfKitsLeastZoom() throws {
        let view = BarPdfView(frame: CGRect(x: 0, y: 0, width: 1_180, height: 700))
        view.document = try a4(3)
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page), landscape: true)
        XCTAssertGreaterThan(view.fitted, 0)
        XCTAssertGreaterThanOrEqual(view.fitted, view.minScaleFactor - 0.001, "a page whole: no smaller than PDFKit lets it be")
        XCTAssertEqual(view.scaleFactor, view.fitted, accuracy: 0.001, "shown at it")
        view.apply(PageViewSettings.Shown(turning: .pages, size: .width), landscape: true)
        XCTAssertGreaterThan(view.fitted, view.scaleFactorForSizeToFit, "across: more than whole in landscape")
        view.apply(PageViewSettings.Shown(turning: .scroll, size: .page), landscape: true)
        XCTAssertEqual(view.fitted, 0, "nothing chosen while the pages scroll")
    }

    /// The view the PDF shows follows «Вид страницы»: pairs sliding by one page, the pages in the bar, and «Лентой» as before.
    func testThePdfViewShowsTheChosenViewAndKeepsThePageAcrossAChange() throws {
        let view = try pages(4, landscape: true, PageViewSettings.Shown(turning: .pages, size: .two))
        XCTAssertEqual(view.displayMode, .twoUp)
        view.showView(2)
        XCTAssertEqual(view.first, 2)
        XCTAssertTrue(view.displaysAsBook)
        XCTAssertEqual(view.pagesShown?.first, 2)
        XCTAssertEqual(view.pagesShown?.last, 3, "the bar says «с. 2–3 из 4»")
        view.showView(4)
        XCTAssertEqual(view.first, 3, "the last pair")
        XCTAssertFalse(view.displaysAsBook)
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page), landscape: false)
        XCTAssertEqual(view.displayMode, .singlePage)
        XCTAssertEqual(view.first, 3, "a turn of the iPad keeps the page in view (E-score-11)")
        view.apply(PageViewSettings.Shown(turning: .scroll, size: .page), landscape: true)
        XCTAssertEqual(view.displayMode, .twoUpContinuous)
        XCTAssertFalse(view.displaysAsBook, "the continuous rows pair from the first page, as before")
        XCTAssertNil(view.pagesShown, "the bar counts the pages in view as before")
    }

    func testAPdfOfOnePageShowsItAloneAndDoesNotTurn() throws {
        let view = try pages(1, landscape: true, PageViewSettings.Shown(turning: .pages, size: .two))
        view.showView(1)
        view.turn(1)
        XCTAssertEqual(view.first, 1)
        XCTAssertEqual(view.pagesShown?.last, 1)
    }

    func testThePdfsPagesTakeTheKeysOnlyWhileTheyTurn() throws {
        let view = try pages(3, landscape: false, PageViewSettings.Shown(turning: .pages, size: .page))
        let own = view.keyCommands?.count ?? 0
        view.pageKeys.turns = { true }
        PageViewTests.assertPageKeysFirst(view.keyCommands ?? [])
        XCTAssertTrue(view.canBecomeFirstResponder, "a pedal turns before the pages are touched")
        view.pageKeys.turns = { false }
        XCTAssertEqual(view.keyCommands?.count ?? 0, own)
    }

    /// The PDF's turns as the notes': the keys while the pages turn, on a PDF linked in Files too; no swipe while a stroke is
    /// written (#521 10), and no turn by a key either, so the stroke stays on the page it was begun on.
    func testNothingTurnsThePdfWhileAStrokeIsWritten() throws {
        let pdf = PdfController()
        let view = try pages(3, landscape: false, PageViewSettings.Shown(turning: .pages, size: .page))
        pdf.view = view
        pdf.attachTurns(to: view)
        view.showView(1)
        XCTAssertTrue(view.pageKeys.turns(), "the keys turn while the pages do")
        XCTAssertTrue(pdf.pageTurns.swipes())
        XCTAssertTrue(pdf.pageTurns.edgeTaps())
        pdf.ink.hold(true, pencil: true)
        XCTAssertFalse(pdf.pageTurns.swipes(), "a palm beside the Pencil")
        XCTAssertFalse(pdf.pageTurns.edgeTaps())
        pdf.turn(1)
        XCTAssertEqual(view.first, 1, "a pedal pressed mid-stroke waits")
        pdf.ink.hold(false, pencil: true)
        view.apply(PageViewSettings.Shown(turning: .scroll, size: .page), landscape: false)
        XCTAssertFalse(view.pageKeys.turns(), "«Лентой»: the keys are the view's own")
        XCTAssertFalse(pdf.pageTurns.swipes())
        XCTAssertFalse(pdf.pageTurns.restores())
    }
}
