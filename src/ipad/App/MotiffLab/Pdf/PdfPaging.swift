import PDFKit
import UIKit

// «Вид страницы» on a PDF's pages (ADR 0036 section 3, spec score-reading §4.1–4.2, v1.7 e-4): by the notes' rules and
// the same choice (PageViewModel), turned by the same keys and gestures (Platform/PageTurnInput.swift). In «По страницам»
// PDFKit shows one view at a time (a page, or two side by side) and a turn shows the next at once; nothing here runs in
// «Лентой», the continuous document of before. Not here: half a page ahead, turning by itself, going to a place (e-5).

/// The rules as plain numbers, so the tests check them without a PDF view. They are the notes' rules
/// (Scripts/score/page-turn.ts: `pagesPerView`, `viewStart`, `turnedTo`, `withinView`), held here for PDFKit as `PageRest`
/// holds the notes' rest: the notes' pages are a web page and the PDF's are PDFKit's, and neither runs the other's code.
enum PdfTurn {
    /// PDFKit's layout: one view at a time while the pages turn (`paging`), two side by side or one, else the continuous
    /// document, two to a row in landscape.
    static func mode(_ paging: PageViewSettings.Size?, landscape: Bool) -> PDFDisplayMode {
        switch paging {
        case nil: return landscape ? .twoUpContinuous : .singlePageContinuous
        case .two: return .twoUp
        case .page, .width: return .singlePage
        }
    }

    /// How many pages a view shows: two side by side when there are two, else one.
    static func perView(_ size: PageViewSettings.Size, count: Int) -> Int {
        size == .two && count > 1 ? 2 : 1
    }

    /// The first page of the view that holds `page` (from 1) of `count`: two side by side end at the last page.
    static func viewStart(_ page: Int, count: Int, size: PageViewSettings.Size) -> Int {
        min(max(1, page), max(1, count - perView(size, count: count) + 1))
    }

    /// The first page of the view `by` views away from the one starting at `first`, one page a view in either size
    /// (two side by side: 1–2 → 2–3, answer 3а).
    static func turnedTo(_ first: Int, by: Int, count: Int, size: PageViewSettings.Size) -> Int {
        viewStart(first + by.signum(), count: count, size: size)
    }

    /// PDFKit pairs two side by side from the first page (1–2, 3–4), or as a book from the second (1, 2–3, 4–5): a pair that
    /// starts at an even page is a book's, so the pairs slide one page at a time.
    static func asBook(_ first: Int) -> Bool {
        first % 2 == 0
    }

    /// Where «forward» (`by` 1) or «back» (-1) goes on a view taller than the room («По ширине», E-score-10): scrolled `top` of
    /// `end` (the lowest it scrolls to), a room `room` high. While more of the view lies that way it scrolls by the room,
    /// else it turns: forward to the top of the next view, back to the end of the one before. A view that fits turns at once.
    static func within(top: CGFloat, room: CGFloat, end: CGFloat, by: Int) -> (turn: Int, top: CGFloat) {
        let lowest = max(0, end)
        if by > 0 {
            return top < lowest - 1 ? (0, min(top + room, lowest)) : (1, 0)
        }
        if by < 0 {
            return top > 1 ? (0, max(0, top - room)) : (-1, lowest)
        }
        return (0, min(max(0, top), lowest))
    }

    /// The zoom at which a page and PDFKit's margins at its sides (at the pages' scale, E-pdf-4) fill a room `across` wide
    /// («По ширине»); the page's width as it shows, so a page turned a quarter shows its height across. 0 where nothing is
    /// laid out yet.
    static func widthScale(page: CGSize, rotation: Int, across: CGFloat, margins: CGFloat) -> CGFloat {
        let shown = abs(rotation) % 180 == 0 ? page.width : page.height
        guard shown > 0, across > 0 else { return 0 }
        return across / (shown + margins)
    }
}

extension BarPdfView {
    /// The view for the screen's shape (PageViewModel): PDFKit's layout for it, and the page in view stays in view
    /// (E-score-11, E-pdf-7). With no document yet, only the layout.
    func apply(_ shown: PageViewSettings.Shown, landscape: Bool) {
        let size: PageViewSettings.Size? = shown.turning == .pages ? shown.size : nil
        let mode = PdfTurn.mode(size, landscape: landscape)
        guard size != paging || mode != displayMode else { return }
        let inView = paging != nil ? first : currentPage.flatMap { page in document.map { $0.index(for: page) + 1 } } ?? first
        paging = size
        displayMode = mode
        // The book's pairs are only for two side by side turned one page at a time (`showView`).
        if mode != .twoUp { displaysAsBook = false }
        autoScales = true
        if let page = document?.page(at: inView - 1) { rest(on: page) }
        focusPages()
    }

    /// Shows the view that holds `page` (from 1; past the last, the last) at once, at the chosen size, `fraction` down its
    /// first page under the top strip (0 its top, 1 its end).
    func showView(_ page: Int, fraction: CGFloat = 0) {
        guard let paging, let document, document.pageCount > 0 else { return }
        first = PdfTurn.viewStart(page, count: document.pageCount, size: paging)
        guard let start = document.page(at: first - 1) else { return }
        if displayMode == .twoUp { displaysAsBook = PdfTurn.asBook(first) }
        go(to: start)
        fit(start)
        rest(on: start, at: fraction)
    }

    /// The chosen size for the view starting at `page`: whole («Страница», «Две рядом»), which PDFKit fits for each page
    /// at its own proportions, or across the room («По ширине»).
    func fit(_ page: PDFPage) {
        let across = paging == .width ? widthScale(page) : 0
        scaleFactor = across > 0 ? across : scaleFactorForSizeToFit
        autoScales = across <= 0
    }

    private func widthScale(_ page: PDFPage) -> CGFloat {
        PdfTurn.widthScale(
            page: page.bounds(for: displayBox).size, rotation: page.rotation, across: bounds.width,
            margins: pageBreakMargins.left + pageBreakMargins.right
        )
    }

    /// Whether a pinch has zoomed the view in from the chosen size.
    var zoomed: Bool {
        guard paging != nil, let page = document?.page(at: first - 1) else { return false }
        let chosen = paging == .width ? widthScale(page) : scaleFactorForSizeToFit
        // PDFKit shows nothing smaller than its least zoom, so a size below it is chosen at it.
        return chosen > 0 && scaleFactor > max(chosen, minScaleFactor) * 1.01
    }

    /// The pages the view shows while they turn, from 1; nil while they scroll.
    var pagesShown: (first: Int, last: Int)? {
        guard let paging, let count = document?.pageCount, count > 0 else { return nil }
        let start = PdfTurn.viewStart(first, count: count, size: paging)
        return (start, min(count, start + PdfTurn.perView(paging, count: count) - 1))
    }

    /// Turns `by` views forward (1) or back (-1) at the chosen size; a view taller than the room scrolls within itself
    /// first (`PdfTurn.within`). Zoomed in, the turn brings the chosen size back with the next view (E-score-12). Nothing
    /// while the pages scroll, nor past the first or the last view.
    func turn(_ by: Int) {
        guard let paging, let document, let scroll, by != 0 else { return }
        let lowest = -scroll.adjustedContentInset.top
        let end = scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height - lowest
        let zoomedIn = zoomed
        let step = zoomedIn ? (turn: by.signum(), top: CGFloat(0)) : PdfTurn.within(top: scroll.contentOffset.y - lowest, room: scroll.bounds.height, end: end, by: by)
        guard step.turn != 0 else {
            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: lowest + step.top), animated: false)
            return
        }
        let next = PdfTurn.turnedTo(first, by: step.turn, count: document.pageCount, size: paging)
        guard next != first || zoomedIn else { return }
        showView(next, fraction: step.turn < 0 && next != first ? 1 : 0)
    }

    /// Back to the chosen size after a pinch (two fingers tapped twice, «Вернуть размер»), at the same place on the page.
    func restoreSize() {
        guard paging != nil else { return }
        showView(first, fraction: CGFloat(viewState()?.place.fraction ?? 0))
    }

    /// While the pages turn they take the keyboard's keys and the pedals whenever nothing is typed in (`keyCommands`), so a
    /// pedal turns them before the player first touches them; a field with the focus keeps it.
    func focusPages() {
        guard paging != nil, window != nil, !Typing.shared.focus.editing, !isFirstResponder else { return }
        becomeFirstResponder()
    }
}

extension PdfController {
    private var pages: BarPdfView? { view as? BarPdfView }

    /// Whether a pinch has zoomed the pages in from the chosen size, for «Вернуть размер».
    var zoomed: Bool { pages?.zoomed ?? false }

    /// Turns the pages `by` views (the keys, the pedals, the swipes, the edges, VoiceOver), never while a stroke is being
    /// written, so the stroke stays on the page it was begun on (#521 10, as the notes' swipes; E-pdf-6).
    func turn(_ by: Int) {
        guard !ink.down else { return }
        pages?.turn(by)
    }

    func restoreSize() {
        pages?.restoreSize()
    }

    func focusPages() {
        pages?.focusPages()
    }

    /// What turns the pages' view (PageTurnGestures, the keys): only while the pages turn, the swipes and the taps at the
    /// edges at the chosen size and while no stroke is being written; two fingers tapped twice bring the size back. On a
    /// PDF linked in Files too, which takes no ink (E-pdf-5).
    func attachTurns(to view: BarPdfView) {
        pageTurns.attach(to: view, edgeTaps: true)
        let turns: () -> Bool = { [weak self, weak view] in
            guard let self, let view else { return false }
            return view.paging != nil && !view.zoomed && !self.ink.down
        }
        pageTurns.swipes = turns
        pageTurns.edgeTaps = turns
        pageTurns.restores = { [weak view] in view?.paging != nil }
        pageTurns.turned = { [weak self] by in self?.turn(by) }
        pageTurns.restored = { [weak self] in self?.restoreSize() }
        view.pageKeys.turns = { [weak view] in view?.paging != nil }
        view.pageKeys.turned = { [weak self] by in self?.turn(by) }
        if let pan = view.scroll?.panGestureRecognizer { pageTurns.follow(pan) }
    }
}
