import PDFKit
import UIKit

// «Вид страницы» on a PDF's pages (ADR 0036 section 3, spec score-reading §4.1–4.2, v1.7 e-4): by the notes' rules and
// the same choice (PageViewModel), turned by the same keys and gestures (Platform/PageTurnInput.swift). In «По страницам»
// PDFKit shows one view at a time (a page, or two side by side) and a turn shows the next at once; nothing here runs in
// «Лентой», the continuous document of before. Not here: half a page ahead, turning by itself, going to a place (e-5).

/// The rules as plain numbers, so the tests check them without a PDF view. They are the notes' rules
/// (Scripts/score/page-turn.ts: `pagesPerView`, `viewStart`, `turnedTo`, `viewPages`, `withinView`), held here for PDFKit
/// as `PageRest` holds the notes' rest: the notes' pages are a web page and the PDF's are PDFKit's, and neither runs the
/// other's code (the lead's decision 25). One case table keeps the two the same: tests/contracts/page-turn.json.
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

    /// The pages a view starting at `first` shows, from 1.
    static func viewPages(_ first: Int, count: Int, size: PageViewSettings.Size) -> (first: Int, last: Int) {
        let start = viewStart(first, count: count, size: size)
        return (start, min(count, start + perView(size, count: count) - 1))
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

    /// A page's size as it shows: a page turned a quarter shows its height across.
    static func shown(_ page: CGSize, rotation: Int) -> CGSize {
        abs(rotation) % 180 == 0 ? page : CGSize(width: page.height, height: page.width)
    }

    /// The zoom at which a page shows across the `room` («По ширине», spec §4.2), from `whole`, PDFKit's own zoom for the
    /// whole page (`scaleFactorForSizeToFit`). PDFKit lays a page out with more round it than its `margins` (twice them, a
    /// run on the simulator showed: 700 / 0.813 = 842 + 2 × 9.5), so how much more is read from its whole fit: on the side
    /// that limits it, the page and that much round it fill the room; across, the page with as much round it fills the
    /// room's width. 0 where nothing is laid out.
    static func widthFit(whole: CGFloat, page: CGSize, room: CGSize, margins: UIEdgeInsets) -> CGFloat {
        guard whole > 0, page.width > 0, room.width > 0 else { return 0 }
        let across = margins.left + margins.right
        let high = margins.top + margins.bottom
        let times = [(room.width / whole - page.width, across), (room.height / whole - page.height, high)]
            .compactMap { (extra, margin) -> CGFloat? in margin > 0 ? max(0, extra / margin) : nil }.min() ?? 0
        return room.width / (page.width + times * across)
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
    /// first page under the top strip (0 its top, 1 its end), once laid out (fitted then, `layoutSubviews`).
    func showView(_ page: Int, fraction: CGFloat = 0) {
        guard let paging, let document, document.pageCount > 0 else { return }
        first = PdfTurn.viewStart(page, count: document.pageCount, size: paging)
        guard let start = document.page(at: first - 1) else { return }
        if displayMode == .twoUp { displaysAsBook = PdfTurn.asBook(first) }
        go(to: start)
        fit()
        rest(on: start, at: fraction)
    }

    /// The view at the chosen size (`fitted`); nothing while the view has no size yet, as it is fitted again once it has.
    /// PDFKit's least zoom stays its own: it is its whole fit, and no chosen size is below it.
    func fit() {
        let scale = fitted
        guard scale > 0 else { return }
        autoScales = false
        scaleFactor = scale
    }

    /// The zoom of the chosen size for the view shown and the room now: PDFKit's own fit of the whole view for «Страница» and
    /// «Две рядом» (its layout, its margins), across the room for «По ширине» (`PdfTurn.widthFit`); 0 with no size or pages.
    var fitted: CGFloat {
        guard let paging, let page = document?.page(at: first - 1), bounds.width > 0, bounds.height > 0 else { return 0 }
        let whole = scaleFactorForSizeToFit
        guard paging == .width else { return whole.isFinite ? max(0, whole) : 0 }
        let shown = PdfTurn.shown(page.bounds(for: displayBox).size, rotation: page.rotation)
        return PdfTurn.widthFit(whole: whole, page: shown, room: bounds.size, margins: pageBreakMargins)
    }

    /// Whether a pinch has zoomed the view in from the chosen size.
    var zoomed: Bool {
        let chosen = fitted
        return chosen > 0 && scaleFactor > chosen * 1.01
    }

    /// The pages the view shows while they turn, from 1; nil while they scroll.
    var pagesShown: (first: Int, last: Int)? {
        guard let paging, let count = document?.pageCount, count > 0 else { return nil }
        return PdfTurn.viewPages(first, count: count, size: paging)
    }

    /// Turns `by` views forward (1) or back (-1) at the chosen size; a view taller than the room scrolls within itself
    /// first (`PdfTurn.within`). Zoomed in, the turn brings the chosen size back with the next view (E-score-12). Nothing
    /// while the pages scroll, nor past the first or the last view.
    func turn(_ by: Int) {
        guard let paging, let document, let scroll, let start = document.page(at: first - 1), by != 0 else { return }
        // Measured from where the view rests (`place`), a gap below the top strip, not from the scroll view's top: else
        // the first «back» at the top of a page taller than the room only moved it by the gap.
        let rest = restOffset(start, at: 0, in: scroll)
        let end = restOffset(start, at: 1, in: scroll) - rest
        let zoomedIn = zoomed
        let step = zoomedIn ? (turn: by.signum(), top: CGFloat(0)) : PdfTurn.within(top: scroll.contentOffset.y - rest, room: scroll.bounds.height, end: end, by: by)
        guard step.turn != 0 else {
            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: rest + step.top), animated: false)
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
