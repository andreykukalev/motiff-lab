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

    func testOnePageAViewTurnsPageByPageAndStopsAtTheFirstAndTheLast() {
        XCTAssertEqual(PdfTurn.turnedTo(1, by: 1, count: 4, size: .page), 2)
        XCTAssertEqual(PdfTurn.turnedTo(4, by: 1, count: 4, size: .page), 4)
        XCTAssertEqual(PdfTurn.turnedTo(1, by: -1, count: 4, size: .width), 1)
        XCTAssertEqual(PdfTurn.turnedTo(1, by: 1, count: 1, size: .page), 1, "a PDF of one page does not turn")
        XCTAssertEqual(PdfTurn.viewStart(9, count: 4, size: .page), 4, "past the last page, the last")
    }

    /// Answer 3а: two side by side turn one page at a time, 1–2 → 2–3 → 3–4, the pair at an even page PDFKit's book pair.
    func testTwoSideBySideTurnOnePageAtATime() {
        XCTAssertEqual(PdfTurn.turnedTo(1, by: 1, count: 4, size: .two), 2)
        XCTAssertEqual(PdfTurn.turnedTo(2, by: 1, count: 4, size: .two), 3)
        XCTAssertEqual(PdfTurn.turnedTo(3, by: 1, count: 4, size: .two), 3, "no view after the last pair")
        XCTAssertEqual(PdfTurn.viewStart(4, count: 4, size: .two), 3, "the last page shows in the last pair")
        XCTAssertEqual(PdfTurn.viewStart(1, count: 1, size: .two), 1, "one page shows alone")
        XCTAssertFalse(PdfTurn.asBook(1), "1–2, 3–4: PDFKit's pairs from the first page")
        XCTAssertTrue(PdfTurn.asBook(2), "2–3: a book's pair")
    }

    /// E-score-10 on the PDF: forward scrolls a view taller than the room by the room, then shows the top of the next.
    func testAViewTallerThanTheRoomScrollsWithinItselfThenTurns() {
        XCTAssertEqual(PdfTurn.within(top: 0, room: 700, end: 400, by: 1).top, 400, "the rest of the page first, no further than its end")
        XCTAssertEqual(PdfTurn.within(top: 0, room: 700, end: 400, by: 1).turn, 0)
        XCTAssertEqual(PdfTurn.within(top: 400, room: 700, end: 400, by: 1).turn, 1, "after its end, the next")
        XCTAssertEqual(PdfTurn.within(top: 900, room: 700, end: 1_300, by: -1).top, 200)
        let back = PdfTurn.within(top: 0, room: 700, end: 400, by: -1)
        XCTAssertEqual(back.turn, -1, "back from its top, the one before")
        XCTAssertEqual(PdfTurn.within(top: 0, room: 700, end: 0, by: 1).turn, 1, "a page that fits turns at once")
    }

    /// Mixed pages: «По ширине» fits each page's own width as it shows, a page turned a quarter by its height.
    func testByWidthFitsEachPagesOwnWidthAsItShows() {
        let page = CGSize(width: 595, height: 842)
        XCTAssertEqual(PdfTurn.widthScale(page: page, rotation: 0, across: 1_254, margins: 32), 2, accuracy: 0.001)
        XCTAssertEqual(PdfTurn.widthScale(page: page, rotation: 90, across: 874, margins: 32), 1, accuracy: 0.001, "turned: its height across")
        XCTAssertEqual(PdfTurn.widthScale(page: page, rotation: 0, across: 0, margins: 32), 0, "nothing laid out yet")
    }

    func testATapTurnsOnlyWithinAFingersWidthOfTheEdges() {
        XCTAssertEqual(PageTurnGestures.edgeTurn(10, width: 834, zone: 44), -1)
        XCTAssertEqual(PageTurnGestures.edgeTurn(44, width: 834, zone: 44), 0, "beyond the zone a tap is the page's")
        XCTAssertEqual(PageTurnGestures.edgeTurn(417, width: 834, zone: 44), 0)
        XCTAssertEqual(PageTurnGestures.edgeTurn(800, width: 834, zone: 44), 1)
        XCTAssertEqual(PageTurnGestures.edgeTurn(CGFloat.ds("h-touch") - 1, width: 834), -1, "the zone is the kit's h-touch, as on the notes")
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
        XCTAssertEqual(view.keyCommands?.count, own + PageTurnKey.keys.count)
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
