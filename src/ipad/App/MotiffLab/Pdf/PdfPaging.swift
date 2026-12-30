import PDFKit
import UIKit

// How a PDF's pages show (ADR 0036 section 3, spec score-reading §4.1–4.2, v1.7 e-4): by the notes' rules and a choice of
// their own (PdfViewModel), turned by the same keys and gestures (Platform/PageTurnInput.swift). In «Страницами»
// PDFKit shows one view at a time (a page, or two side by side) and a turn shows the next at once; nothing here runs in
// «Лентой», the continuous document of before. One page whole turns first to the next one's top half over it («Половина
// страницы заранее», v1.7 e-5); its line is between the bands of ink nearest the page's middle, as no systems are known on
// a PDF's page. Nothing here turns by itself.

/// The rules as plain numbers, so the tests check them without a PDF view. They are the notes' rules
/// (Scripts/score/page-turn.ts: `pagesPerView`, `viewStart`, `turnedTo`, `viewPages`, `withinView`; the half page ahead's
/// are PdfAhead's), held here for PDFKit as `PageRest` holds the notes' rest: the notes' pages are a web page and the
/// PDF's are PDFKit's, and neither runs the other's code (the lead's decision 25). One case table keeps the two the same:
/// tests/contracts/page-turn.json.
enum PdfTurn {
    /// PDFKit's layout: one view at a time while the pages turn, else the continuous document; two side by side or one.
    static func mode(_ shown: PageViewSettings.Shown) -> PDFDisplayMode {
        switch shown.turning {
        case .pages: return shown.size == .two ? .twoUp : .singlePage
        case .scroll: return shown.size == .two ? .twoUpContinuous : .singlePageContinuous
        }
    }

    /// The pages of the continuous document's row with `page` in it, `across` to a row, the first row from page 1.
    static func row(of page: Int, across: Int, count: Int) -> ClosedRange<Int> {
        let first = page - (page - 1) % across
        return first...max(first, min(first + across - 1, count))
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
    /// Their way from one view to another.
    var way: PdfWay { PdfWay(pages: self) }

    /// The view for the screen's shape (PdfViewSettings), `beside` a panel the first of two, the pages `enlarged` from their
    /// whole size, or beside the panel with their `white` past the room's edges: PDFKit's layout for it, and the page in view
    /// stays in view (E-score-11, E-pdf-7). With no document yet, only the layout.
    func apply(_ shown: PageViewSettings.Shown, beside: Bool = false, enlarged: CGFloat = 1, white: CGFloat = 0) {
        let sameRoom = pair.beside == beside
        pair.stands(beside: beside)
        // A page the musician has enlarged meanwhile stays as they hold it.
        let refits = beside && white != self.white && !zoomed && scroll?.isZooming != true
        self.white = white
        let whole = aheadOn != shown.ahead && ahead != nil
        let begins = shown.ahead && !aheadOn
        aheadOn = shown.ahead
        let size: PageViewSettings.Size? = shown.turning == .pages ? shown.size : nil
        let mode = PdfTurn.mode(shown)
        guard whole || size != paging || mode != displayMode || enlarged != self.enlarged else {
            if refits { showView(first) } else if begins { makeAhead() }
            return
        }
        // In another room the pages go with the frame round them (PolkaFrameMotion).
        if sameRoom { way.dissolve { lay(size, mode, enlarged) } } else { lay(size, mode, enlarged) }
        focusPages()
    }

    /// The pages laid out anew at the chosen `size` in PDFKit's `mode`, the page in view staying in view.
    private func lay(_ size: PageViewSettings.Size?, _ mode: PDFDisplayMode, _ enlarged: CGFloat) {
        hideAhead()
        let now = paging != nil ? first : currentPage.flatMap { page in document.map { $0.index(for: page) + 1 } } ?? first
        let inView = pair.begins(with: now, from: paging, to: size)
        paging = size
        displayMode = mode
        self.enlarged = enlarged
        // The book's pairs are only for two side by side turned one page at a time (`showView`).
        if mode != .twoUp { displaysAsBook = false }
        autoScales = true
        if let page = document?.page(at: inView - 1) { rest(on: page) }
    }

    /// Shows the view that holds `page` (from 1; past the last, the last) at once, at the chosen size, `fraction` down its
    /// first page under the top strip (0 its top, 1 its end), once laid out (fitted then, `layoutSubviews`).
    func showView(_ page: Int, fraction: CGFloat = 0) {
        hideAhead()
        guard let paging, let document, document.pageCount > 0 else { return }
        first = PdfTurn.viewStart(page, count: document.pageCount, size: paging)
        guard let start = document.page(at: first - 1) else { return }
        takeLinksOff()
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
    /// «Две рядом» (its layout, its margins), larger beside a panel as the page's white allows (`PdfWhites`), across the room
    /// for «По ширине» (`PdfTurn.widthFit`), and `enlarged` from it; 0 with no size or pages. While the pages scroll, PDFKit's
    /// own fit `enlarged`; 0 where that is the fit itself, which PDFKit keeps by itself (`autoScales`).
    var fitted: CGFloat {
        guard bounds.width > 0, bounds.height > 0 else { return 0 }
        guard paging == nil else { return chosen * enlarged }
        let across = scaleFactorForSizeToFit
        return enlarged == 1 || !across.isFinite ? 0 : max(0, across * enlarged)
    }

    /// The zoom of the chosen size while the pages turn, not enlarged.
    private var chosen: CGFloat {
        guard let paging, let page = pageSize else { return 0 }
        let whole = scaleFactorForSizeToFit
        guard paging == .width else {
            guard whole.isFinite, whole > 0 else { return 0 }
            guard pair.beside, paging == .page, enlarged == 1 else { return whole }
            return whole * PdfWhites.grown(whole: whole, page: page, room: bounds.size, margins: pageBreakMargins, white: white)
        }
        return PdfTurn.widthFit(whole: whole, page: page, room: bounds.size, margins: pageBreakMargins)
    }

    /// The size of the view's first page as it shows.
    private var pageSize: CGSize? {
        document?.page(at: first - 1).map { PdfTurn.shown($0.bounds(for: displayBox).size, rotation: $0.rotation) }
    }

    /// Whether a pinch has zoomed the view in from the chosen size.
    var zoomed: Bool {
        let chosen = fitted
        return chosen > 0 && scaleFactor > chosen * 1.01
    }

    /// The pages the view shows while they turn, from 1, the next one too while its top shows; nil while they scroll.
    var pagesShown: (first: Int, last: Int)? {
        guard let paging, let count = document?.pageCount, count > 0 else { return nil }
        let shown = PdfTurn.viewPages(first, count: count, size: paging)
        return ahead == nil ? shown : (shown.first, min(shown.last + 1, count))
    }

    /// Whether the pages at the size chosen are wider than the room, so that a finger led across moves them.
    var wide: Bool { enlarged > 1 && (scroll.map { $0.contentSize.width > $0.bounds.width + 1 } ?? false) }

    /// Turns `by` views forward (1) or back (-1) at the chosen size; a view taller than the room scrolls within itself
    /// first (`PdfTurn.within`), but not where the turn names its page (`whole`: an arrow with a number, a swipe). Zoomed in,
    /// the turn brings the chosen size back with the next view (E-score-12). Nothing while the pages scroll, nor past the
    /// first or the last view: false then.
    @discardableResult
    func turn(_ by: Int, whole: Bool = false) -> Bool {
        guard let paging, let document, let scroll, let start = document.page(at: first - 1), by != 0 else { return true }
        // One page whole: forward first shows the next one's top half over it, back from that shows the page whole again.
        let part = aheadPart()
        let half = PdfAhead.aheadStep(half: ahead != nil, by: by, ahead: part != nil)
        if half.turn == 0 {
            way.half(by) { if half.half, let part { showAhead(part) } else { hideAhead() } }
            rested()
            return true
        }
        // Measured from where the view rests (`place`), a gap below the top strip, not from the scroll view's top: else
        // the first «back» at the top of a page taller than the room only moved it by the gap.
        let rest = restOffset(start, at: 0, in: scroll)
        let end = restOffset(start, at: 1, in: scroll) - rest
        let zoomedIn = zoomed
        let step = zoomedIn || whole
            ? (turn: by.signum(), top: CGFloat(0)) : PdfTurn.within(top: scroll.contentOffset.y - rest, room: scroll.bounds.height, end: end, by: by)
        guard step.turn != 0 else {
            way.ride { scroll.contentOffset.y = rest + step.top }
            rested()
            return true
        }
        let next = PdfTurn.turnedTo(first, by: step.turn, count: document.pageCount, size: paging)
        guard next != first || zoomedIn else { return false }
        if next != first { pair.turnedByHand() }
        way.leaf(zoomedIn ? 0 : next - first) { showView(next, fraction: step.turn < 0 && next != first && !whole ? 1 : 0) }
        return true
    }

    /// Whether a turn forward has nowhere to go: the last view, at its end where it is taller than the room.
    var atEnd: Bool {
        guard let paging, let document, let scroll, ahead == nil, !zoomed, let page = document.page(at: first - 1) else { return false }
        guard PdfTurn.viewPages(first, count: document.pageCount, size: paging).last == document.pageCount else { return false }
        let rest = restOffset(page, at: 0, in: scroll)
        return PdfTurn.within(top: scroll.contentOffset.y - rest, room: scroll.bounds.height, end: restOffset(page, at: 1, in: scroll) - rest, by: 1).turn != 0
    }


    /// Opens the view that begins with page `number` (from 1; past the last, the last), chosen by the musician; `led` by a finger, at once under it.
    func turn(to number: Int, led: Bool = false) {
        guard let document, let page = document.page(at: max(0, min(number, document.pageCount) - 1)) else { return }
        pair.turnedByHand()
        let by = paging.map { PdfTurn.viewStart(number, count: document.pageCount, size: $0) - first } ?? 0
        guard !led else {
            way.stop()
            return rest(on: page)
        }
        way.leaf(by) { rest(on: page) }
    }

    /// Back to the chosen size after a pinch (two fingers tapped twice, «Вернуть размер»), at the same place on the page.
    func restoreSize() {
        guard paging != nil else { return }
        way.dissolve { showView(first, fraction: CGFloat(viewState()?.place.fraction ?? 0)) }
    }

    /// While the pages turn they take the keyboard's keys and the pedals whenever nothing is typed in (`keyCommands`), so a
    /// pedal turns them before the player first touches them; while the panels are away, scrolling too, for Escape
    /// (`leaves`); a field with the focus keeps it.
    func focusPages() {
        guard paging != nil || leaves, window != nil, !Typing.shared.focus.editing, !isFirstResponder else { return }
        becomeFirstResponder()
    }
}

extension PdfController {
    private var pages: BarPdfView? { view as? BarPdfView }

    /// The pages in view, from 1; 0 with none yet.
    var inView: ClosedRange<Int> { page...max(page, lastPage) }

    /// The pages in view whole: without the next one, whose top shows over the last (`ahead`).
    var inWhole: ClosedRange<Int> { ahead ? page...page : inView }

    /// Whether the next page's top shows over the page in view.
    var ahead: Bool { pages?.ahead != nil }

    /// How many pages the continuous document has to a row; nil while the pages turn.
    var rows: Int? { pages.flatMap { $0.paging == nil ? ($0.displayMode == .twoUpContinuous ? 2 : 1) : nil } }

    /// Whether a pinch has zoomed the pages in from the chosen size, for «Вернуть размер».
    var zoomed: Bool { pages?.zoomed ?? false }

    /// Whether the musician turned a page since the pages came on the screen (`PdfPair`).
    var turned: Bool { pages?.pair.turned ?? false }

    /// Turns the pages `by` views (the arrows, the keys, the pedals, the swipes, VoiceOver; `whole`, BarPdfView.turn), never
    /// while a stroke is being written, so the stroke stays on the page it was begun on (#521 10, as the notes' swipes; E-pdf-6).
    /// Past the first or the last view the gestures' `past` is told.
    func turn(_ by: Int, whole: Bool = false) {
        // A PDF that cannot be read has no pages: any turn is past them.
        guard !ink.down, let pages else { return document == nil ? pageTurns.past(by) : () }
        if !pages.turn(by, whole: whole) { pageTurns.past(by) }
    }

    /// Whether the pages are on the screen and turn one view at a time.
    var turnsPages: Bool { pages.map { $0.paging != nil && $0.window != nil } ?? false }

    /// The first page's top, or the last page's end, at the chosen size; nothing until the pages turn one view at a time.
    func showEnd(last: Bool) {
        pages?.pair.turnedByHand()
        pages?.showView(last ? pageCount : 1, fraction: last ? 1 : 0)
    }

    /// Opens the view that begins with `page`, chosen by the musician; never while a stroke is being written, as a turn.
    func turn(to page: Int, led: Bool = false) {
        guard !ink.down else { return }
        pages?.turn(to: page, led: led)
    }

    func restoreSize() {
        pages?.restoreSize()
    }

    func focusPages() {
        pages?.focusPages()
    }

    /// What turns the pages' view (PageTurnGestures, the keys): only while the pages turn, the swipes at the chosen size
    /// and while no stroke is being written; two fingers tapped twice bring the size back. A tap turns nowhere: the whole
    /// page is paper (canvas PS-14; E-pdf-5).
    func attachTurns(to view: BarPdfView) {
        pageTurns.attach(to: view, swipes: true)
        pageTurns.swipes = { [weak self, weak view] in
            guard let self, let view else { return false }
            return view.paging != nil && !view.zoomed && !view.wide && !self.ink.down
        }
        pageTurns.restores = { [weak view] in view?.paging != nil }
        pageTurns.turned = { [weak self] by in self?.turn(by, whole: true) }
        // The pages scrolled away from are left as by a turn (E-pdf-18), but not those a touch slipped on.
        pageTurns.scrolled = { [weak view] in if view?.paging == nil { view?.pair.turnedByHand() } }
        pageTurns.restored = { [weak self] in self?.restoreSize() }
        view.paper.takes = { [weak self] type in self?.ink.leaves(type) ?? true }
        view.paper.flicked = { [weak self] speed in self?.pageTurns.flicked(speed) }
        view.paper.returned = { [weak view] _ in if view?.paging == nil { view?.pair.cameBack() } }
        // No stroke begins on the next page's top half shown over the page.
        ink.refuses = { [weak view] point in view?.aheadCovers(point) ?? false }
        view.pageKeys.turns = { [weak view] in view?.paging != nil }
        view.pageKeys.turned = { [weak self] by in self?.turn(by) }
        view.rested = { [weak self, weak view] in
            if let shown = view?.pagesShown { self?.shown(first: shown.first, last: shown.last) }
            self?.ends(view?.atEnd == true)
            self?.rested()
        }
        if let pan = view.scroll?.panGestureRecognizer { pageTurns.follow(pan) }
    }
}
