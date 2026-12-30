import PDFKit
import XCTest

@testable import MotiffLab

/// A PDF's pages as paper (kit rules, «Скрыть панели»; canvas PS-09, PS-14, PS-15): two of them with a line between, a
/// touch of them for the panels, no links.
@MainActor
final class PdfPaperTests: XCTestCase {
    /// The pages' view as PdfPages makes it, with `count` A4 pages.
    private func pages(_ count: Int, _ size: PageViewSettings.Size, landscape: Bool, turning: PageViewSettings.Turning = .pages) throws -> BarPdfView {
        let view = BarPdfView()
        view.displaysPageBreaks = true
        view.pageBreakMargins = PdfPages.margins
        view.apply(PageViewSettings.Shown(turning: turning, size: size))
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

    /// E-recscreen-24: under a recording the pages take no keys and no pedals, whoever asks for the keyboard, and have them back after it.
    func testCoveredPagesTakeNoKeysUntilTheyShowAgain() throws {
        let view = try pages(2, .page, landscape: false)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 834, height: 1_194))
        defer { window.isHidden = true }
        window.makeKeyAndVisible()
        window.addSubview(view)
        view.focusPages()
        XCTAssertTrue(view.isFirstResponder)
        view.covered = true
        XCTAssertFalse(view.isFirstResponder)
        view.focusPages()
        XCTAssertFalse(view.isFirstResponder, "a field over the recording let the keyboard go")
        view.covered = false
        XCTAssertTrue(view.isFirstResponder)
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
            let line = { view.divider.line.convert(view.divider.line.bounds, to: view) }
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
            let gap = view.divider.convert(view.divider.bounds, to: view)
            XCTAssertEqual(gap.minX, pages[0].maxX, accuracy: 1, "white from one page to the other, \(height)")
            XCTAssertEqual(gap.maxX, pages[1].minX, accuracy: 1, "\(height)")
            XCTAssertGreaterThan(pages[0].height, height * 0.95, "as high as the room, \(height)")
            XCTAssertLessThanOrEqual(pages[0].height, height, "whole, \(height)")
        }
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page))
        view.layoutIfNeeded()
        await until { view.divider.superview == nil }
        XCTAssertNil(view.divider.superview, "neither beside one page")
        withExtendedLifetime(window) {}
    }

    /// Escape brings the panels back as a touch does, and is the pages' key only while they are away.
    func testEscapeIsThePagesOnlyWhileThePanelsAreAway() throws {
        let view = try pages(2, .page, landscape: false)
        let escapes = { (view.keyCommands ?? []).filter { $0.input == UIKeyCommand.inputEscape } }
        XCTAssertTrue(escapes().isEmpty)
        var touches = 0
        view.paper.touched = { _, _ in touches += 1 }
        view.leaves = true
        let command = try XCTUnwrap(escapes().first)
        _ = view.perform(try XCTUnwrap(command.action), with: command)
        XCTAssertEqual(touches, 1)
    }

    /// Escape works however the pages go: scrolling, when no key turns them, the pages take the keys as the panels go.
    func testThePagesThatScrollTakeTheKeysWhileThePanelsAreAway() throws {
        let view = try pages(2, .page, landscape: false, turning: .scroll)
        let window = shown(view)
        XCTAssertFalse(view.isFirstResponder, "nothing for the keys to do")
        view.leaves = true
        XCTAssertTrue(view.isFirstResponder)
        withExtendedLifetime(window) {}
    }

    /// The Pencil never touches the paper (ST-01); with the pen on, without «Only draw with Apple Pencil», neither does a
    /// finger, which writes; beside the Pencil a finger's touch is the paper's, but not while a stroke is being written.
    func testAPointerThatWritesTouchesNoPaper() throws {
        let view = try pages(1, .page, landscape: false)
        let controller = PdfController()
        controller.attachTurns(to: view)
        XCTAssertTrue(view.paper.hears(.direct))
        XCTAssertTrue(view.paper.hears(.indirectPointer))
        XCTAssertFalse(view.paper.hears(.pencil), "with no pen on")
        controller.ink.apply(InputRules(writers: [.stylus], surface: .pdf))
        XCTAssertFalse(view.paper.hears(.pencil))
        XCTAssertTrue(view.paper.hears(.direct))
        controller.ink.hold(true, pencil: true)
        XCTAssertFalse(view.paper.hears(.direct), "beside a stroke")
        controller.ink.hold(false, pencil: true)
        controller.ink.apply(InputRules(writers: [.finger], surface: .pdf))
        XCTAssertFalse(view.paper.hears(.direct))
    }

    /// E-pdf-9: a link on a page in view is no more than the page, so a touch of it stays in the app.
    func testAPageInViewHasNoLinks() throws {
        let view = try pages(3, .page, landscape: false)
        let page = try linked(view, 2)
        view.showView(2)
        XCTAssertTrue(page.annotations.isEmpty)
    }

    /// The same while the pages scroll, as a page comes into view.
    func testAPageScrolledIntoViewHasNoLinks() async throws {
        let view = try pages(3, .page, landscape: false, turning: .scroll)
        let page = try linked(view, 3)
        let pages = PdfPages.Coordinator(controller: PdfController())
        pages.watch(view)
        let window = shown(view)
        view.go(to: page)
        await until { page.annotations.isEmpty }
        XCTAssertTrue(page.annotations.isEmpty)
        withExtendedLifetime((window, pages)) {}
    }

    /// The page `number` of the view with a link of a shop on it.
    private func linked(_ view: BarPdfView, _ number: Int) throws -> PDFPage {
        let page = try XCTUnwrap(view.document?.page(at: number - 1))
        let link = PDFAnnotation(bounds: CGRect(x: 10, y: 10, width: 100, height: 20), forType: .link, withProperties: nil)
        link.url = URL(string: "https://example.com")
        page.addAnnotation(link)
        return page
    }

    /// The view in the window with the keys, as large as an iPad held upright.
    private func shown(_ view: BarPdfView) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 834, height: 1_194))
        view.frame = window.bounds
        window.windowScene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        window.addSubview(view)
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in window.isHidden = true }
        view.layoutIfNeeded()
        return window
    }
}
