import PDFKit
import UIKit

// «Вид страницы» on a PDF's pages (ADR 0036 section 3, spec score-reading §4.1–4.2, v1.7 e-4): by the notes' rules and
// the same choice (PageViewModel), turned by the same keys and gestures (Platform/PageTurnInput.swift). In «По страницам»
// PDFKit shows one view at a time (a page, or two side by side) and a turn shows the next at once; nothing here runs in
// «Лентой», the continuous document of before. One page whole turns first to the next one's top half over it («Половина
// страницы заранее», v1.7 e-5); its line is between the bands of ink nearest the page's middle, as no systems are known on
// a PDF's page. Nothing here turns by itself; a piece's sound turns the
// pages from outside (Workspace/PolkaPiece/PolkaPdfSound.swift).

/// The rules as plain numbers, so the tests check them without a PDF view. They are the notes' rules
/// (Scripts/score/page-turn.ts: `pagesPerView`, `viewStart`, `turnedTo`, `viewPages`, `withinView`; the half page ahead's
/// are PdfAhead's), held here for PDFKit as `PageRest` holds the notes' rest: the notes' pages are a web page and the
/// PDF's are PDFKit's, and neither runs the other's code (the lead's decision 25). One case table keeps the two the same:
/// tests/contracts/page-turn.json.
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
        fit(whole: whole, page: page, room: room, margins: margins, into: CGSize(width: room.width, height: .infinity))
    }

    /// The zoom at which a page shows whole in `other` than the `room` it was fitted to, with as much round it (`widthFit`).
    static func fit(whole: CGFloat, page: CGSize, room: CGSize, margins: UIEdgeInsets, into other: CGSize) -> CGFloat {
        guard whole > 0, page.width > 0, room.width > 0 else { return 0 }
        let across = margins.left + margins.right
        let high = margins.top + margins.bottom
        let times = [(room.width / whole - page.width, across), (room.height / whole - page.height, high)]
            .compactMap { (extra, margin) -> CGFloat? in margin > 0 ? max(0, extra / margin) : nil }.min() ?? 0
        return min(other.width / (page.width + times * across), other.height / (page.height + times * high))
    }
}

extension BarPdfView {
    /// The view for the screen's shape (PageViewModel): PDFKit's layout for it, and the page in view stays in view
    /// (E-score-11, E-pdf-7). With no document yet, only the layout.
    func apply(_ shown: PageViewSettings.Shown, landscape: Bool) {
        pair.fits(landscape: landscape)
        if aheadOn != shown.ahead {
            aheadOn = shown.ahead
            hideAhead()
        }
        let size: PageViewSettings.Size? = shown.turning == .pages ? shown.size : nil
        let mode = PdfTurn.mode(size, landscape: landscape)
        guard size != paging || mode != displayMode else { return }
        let shown = paging != nil ? first : currentPage.flatMap { page in document.map { $0.index(for: page) + 1 } } ?? first
        let inView = pair.begins(with: shown, from: paging, to: size)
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
        if paging == .page, let page = pageSize { room.keep(scale, page: page, in: bounds.size) }
        autoScales = false
        scaleFactor = scale
    }

    /// The zoom of the chosen size for the view shown and the room now: PDFKit's own fit of the whole view for «Страница» and
    /// «Две рядом» (its layout, its margins), across the room for «По ширине» (`PdfTurn.widthFit`), as in the whole room over a
    /// panel (`room`); 0 with no size or pages.
    var fitted: CGFloat {
        guard let paging, let page = pageSize, bounds.width > 0, bounds.height > 0 else { return 0 }
        let whole = scaleFactorForSizeToFit
        guard paging == .width || room.below > 0 else { return whole.isFinite ? max(0, whole) : 0 }
        if paging != .width {
            let all = CGSize(width: bounds.width, height: bounds.height + room.below)
            return room.kept(page: page, in: all) ?? PdfTurn.fit(whole: whole, page: page, room: bounds.size, margins: pageBreakMargins, into: all)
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
        // One page whole: forward first shows the next one's top half over it, back from that shows the page whole again.
        let part = aheadPart()
        let half = PdfAhead.aheadStep(half: ahead != nil, by: by, ahead: part != nil)
        if half.turn == 0 {
            if half.half, let part { showAhead(part) } else { hideAhead() }
            return
        }
        // Measured from where the view rests (`place`), a gap below the top strip, not from the scroll view's top: else
        // the first «back» at the top of a page taller than the room only moved it by the gap.
        let rest = restOffset(start, at: 0, in: scroll)
        let end = restOffset(start, at: 1, in: scroll) - rest
        let zoomedIn = zoomed
        // Over a panel a turn brings the page it names, whatever of this one is under the panel's edge.
        let step = zoomedIn || room.below > 0 ? (turn: by.signum(), top: CGFloat(0)) : PdfTurn.within(top: scroll.contentOffset.y - rest, room: scroll.bounds.height, end: end, by: by)
        guard step.turn != 0 else {
            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: rest + step.top), animated: false)
            return
        }
        let next = PdfTurn.turnedTo(first, by: step.turn, count: document.pageCount, size: paging)
        guard next != first || zoomedIn else { return }
        if next != first { pair.turnedByHand() }
        showView(next, fraction: step.turn < 0 && next != first && room.below == 0 ? 1 : 0)
    }

    /// Where the halves of the page shown part for the half page ahead, and how far down the next page shows above the
    /// line, as shares of a page's height: only where the player keeps it on, at «Страница» (one page whole), at the chosen
    /// size (not zoomed in, E-score-24), with a page after it whose top shows uncut; else nil, and it turns whole.
    func aheadPart() -> (line: CGFloat, cut: CGFloat)? {
        guard aheadOn, paging == .page, !zoomed, room.below == 0, let document, first < document.pageCount,
              let line = PdfAhead.halfLine(bands(ofPage: first - 1), top: 0, bottom: 1),
              let cut = PdfAhead.aheadCut(bands(ofPage: first), line: line) else { return nil }
        return (line, cut)
    }

    /// The bands of ink of the page at `index` (from 0), read from a small picture of it once and then kept for the
    /// document (`inkBands`), so a turn stays instant (the spec's check 8).
    func bands(ofPage index: Int) -> [PdfAhead.Span] {
        if inkBands.document !== document { inkBands = (document, [:]) }
        if let kept = inkBands.bands[index] { return kept }
        let read = document?.page(at: index).map { PdfAhead.inkSpans(PdfAhead.inkRows($0, box: displayBox)) } ?? []
        inkBands.bands[index] = read
        return read
    }

    /// Shows the next page's top half over the page down to `part`'s line, cut where its ink parts above the line, a
    /// hairline at the line one point thick on the screen, in PDFKit's document view, so it zooms and scrolls with the page.
    /// No stroke begins on it (`aheadCovers`, PdfController.attachTurns); a touch of it is one of the paper, as anywhere on
    /// the page (PdfPaper).
    func showAhead(_ part: (line: CGFloat, cut: CGFloat)) {
        hideAhead()
        guard let document, let page = document.page(at: first - 1), let next = document.page(at: first), let host = documentView else { return }
        let shown = convert(page.bounds(for: displayBox), from: page)
        let frame = host.convert(shown, from: self)
        let picture = UIImageView(image: PdfAhead.top(of: next.thumbnail(of: shown.size, for: displayBox), cut: part.cut, line: part.line))
        picture.frame = CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height * part.line)
        // The document view is scaled with the page: the hair line is the kit's one point on the screen, whatever the scale.
        let hairline = 1 / max(host.convert(CGRect(x: 0, y: 0, width: 1, height: 1), to: self).height, 0.01)
        let rule = UIView(frame: CGRect(x: 0, y: picture.bounds.height - hairline, width: picture.bounds.width, height: hairline))
        rule.backgroundColor = PolkaPalette.hair.light.uiColor
        picture.addSubview(rule)
        picture.accessibilityElementsHidden = true
        host.addSubview(picture)
        ahead = picture
    }

    /// The page shown whole again.
    func hideAhead() {
        ahead?.removeFromSuperview()
        ahead = nil
    }

    /// Whether a point in this view lies on the next page's top half shown over the page.
    func aheadCovers(_ point: CGPoint) -> Bool {
        guard let ahead, let host = ahead.superview else { return false }
        return ahead.frame.contains(host.convert(point, from: self))
    }

    /// Back to the chosen size after a pinch (two fingers tapped twice, «Вернуть размер»), at the same place on the page.
    func restoreSize() {
        guard paging != nil else { return }
        showView(first, fraction: CGFloat(viewState()?.place.fraction ?? 0))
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

    /// The pages in view, and with one that stands for two, as beside a panel, both: the musician turned from neither.
    var inViewOrPair: ClosedRange<Int> { pages?.pair.two(with: page) ?? inView }

    /// Whether a pinch has zoomed the pages in from the chosen size, for «Вернуть размер».
    var zoomed: Bool { pages?.zoomed ?? false }

    /// Whether the pages' room is wider than high (`PdfPair`).
    var landscape: Bool { pages?.pair.landscape ?? false }

    /// Whether the musician turned a page since the pages came on the screen (`PdfPair`).
    var turned: Bool { pages?.pair.turned ?? false }

    /// Turns the pages `by` views (the arrows, the keys, the pedals, the swipes, VoiceOver), never while a stroke is being
    /// written, so the stroke stays on the page it was begun on (#521 10, as the notes' swipes; E-pdf-6).
    func turn(_ by: Int) {
        guard !ink.down else { return }
        pages?.turn(by)
    }

    /// Opens the view that begins with `page`, chosen by the musician; never while a stroke is being written, as a turn.
    func turn(to page: Int) {
        guard !ink.down else { return }
        pages?.pair.turnedByHand()
        go(to: page)
    }

    func restoreSize() {
        pages?.restoreSize()
    }

    func focusPages() {
        pages?.focusPages()
    }

    /// What turns the pages' view (PageTurnGestures, the keys): only while the pages turn, the swipes at the chosen size
    /// and while no stroke is being written; two fingers tapped twice bring the size back. A tap turns nowhere: the whole
    /// page is paper (PdfPaper; canvas PS-14). On a PDF linked in Files too, which takes no ink (E-pdf-5).
    func attachTurns(to view: BarPdfView) {
        pageTurns.attach(to: view, swipes: true)
        pageTurns.swipes = { [weak self, weak view] in
            guard let self, let view else { return false }
            return view.paging != nil && !view.zoomed && !self.ink.down
        }
        pageTurns.restores = { [weak view] in view?.paging != nil }
        pageTurns.turned = { [weak self] by in self?.turn(by) }
        pageTurns.restored = { [weak self] in self?.restoreSize() }
        view.paper.takes = { [weak self] type in self?.ink.leaves(type) ?? true }
        // No stroke begins on the next page's top half shown over the page.
        ink.refuses = { [weak view] point in view?.aheadCovers(point) ?? false }
        view.pageKeys.turns = { [weak view] in view?.paging != nil }
        view.pageKeys.turned = { [weak self] by in self?.turn(by) }
        view.rested = { [weak self] in self?.rested() }
        if let pan = view.scroll?.panGestureRecognizer { pageTurns.follow(pan) }
    }
}
