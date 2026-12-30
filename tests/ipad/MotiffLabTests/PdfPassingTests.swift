import PDFKit
import XCTest

@testable import MotiffLab

/// A PDF's pages on their way (behavior.ru.md, part 10, «Движение»; canvas TL-04): the pages in view are at once the ones turned to, and
/// the sheets seen go the way one leafs, back from where they are too.
@MainActor
final class PdfPassingTests: XCTestCase {
    func testASheetGoesTheWayOneLeafs() {
        let forward = PdfRow.turned([0], at: 0, by: 1, width: 100)
        XCTAssertEqual(forward.sheets, [-100], "the sheet seen lies before the next one")
        XCTAssertEqual(forward.start, 100, "the next one comes from the right")
        let back = PdfRow.turned([0], at: 0, by: -1, width: 100)
        XCTAssertEqual(back.sheets, [100])
        XCTAssertEqual(back.start, -100)
    }

    /// Half-way on the sheets go on from where they are.
    func testATurnHalfWayGoesOnFromWhereTheSheetsAre() {
        let on = PdfRow.turned([-100, 0], at: 40, by: 1, width: 100)
        XCTAssertEqual(on.sheets, [-200, -100])
        XCTAssertEqual(on.start, 140, "the first sheet is seen at -60 still, the second at 40")
        let back = PdfRow.turned([-100, 0], at: 40, by: -1, width: 100)
        XCTAssertEqual(back.sheets, [nil, 100], "the page that left comes back live, not its picture")
        XCTAssertEqual(back.start, -60, "from where its picture was")
    }

    /// Two sheets behind, the one between is still to be seen.
    func testASheetStillToPassIsKept() {
        let row = PdfRow.turned([-200, -100, 0], at: 140, by: 1, width: 100)
        XCTAssertEqual(row.sheets, [-300, -200, -100], "seen at -60, 40 and 140: the last on its way in")
        XCTAssertEqual(row.start, 240)
    }

    func testAKeyHeldDownIsNotOutrunByItsSheets() {
        XCTAssertTrue(PdfRow.outruns(1, at: 90, width: 100))
        XCTAssertFalse(PdfRow.outruns(1, at: 40, width: 100), "more than half seen: it goes on")
        XCTAssertFalse(PdfRow.outruns(-1, at: 90, width: 100), "back at any moment")
        XCTAssertTrue(PdfRow.outruns(-1, at: -90, width: 100))
    }

    func testASheetNoLongerSeenIsLetGo() {
        XCTAssertEqual(PdfRow.turned([-200, -100, 0], at: 10, by: 1, width: 100).sheets, [nil, -200, -100])
    }

    /// The pages are where they are to be at once, for the next touch, and nothing of the way is left over them.
    func testThePagesAreThereAtOnceAndTheWayEnds() async throws {
        try XCTSkipIf(UIAccessibility.isReduceMotionEnabled)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        defer { window.isHidden = true }
        let view = BarPdfView()
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page))
        view.document = try XCTUnwrap(PDFDocument(data: ScanSupport.scannedPdf(pages: 3)))
        view.showView(1)
        view.frame = window.bounds
        window.addSubview(view)
        window.isHidden = false
        await until { view.rests.placed != nil && view.alpha == 1 }
        // Seen once, for a picture of it.
        try await Task.sleep(for: PolkaFrameMotion.frame * 3)
        let passing = { view.subviews.contains { $0 is PdfPassing } }
        view.turn(1)
        XCTAssertEqual(view.first, 2)
        XCTAssertEqual(view.scroll?.transform, .identity, "a touch finds the pages where they are to be")
        XCTAssertTrue(passing())
        view.turn(-1)
        XCTAssertEqual(view.first, 1)
        XCTAssertEqual(view.subviews.filter { $0 is PdfPassing }.count, 1, "one way at a time")
        await until { !passing() }
        XCTAssertFalse(passing())
        XCTAssertEqual(view.scroll?.transform, .identity)
    }

    private func until(_ holds: () -> Bool) async {
        for _ in 0..<150 where !holds() { try? await Task.sleep(for: .milliseconds(20)) }
    }
}
