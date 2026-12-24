import PDFKit
import UIKit

// How a PDF's pages show (ADR 0036 section 3, spec score-reading §4.1–4.2, v1.7 e-4): by the notes' rules and a choice of
// their own (PdfViewModel), turned by the same keys and gestures (Platform/PageTurnInput.swift). In «Страницами»
// PDFKit shows one view at a time (a page, or two side by side) and a turn shows the next at once; nothing here runs in
// «Лентой», the continuous document of before. One page whole turns first to the next one's top half over it («Половина
// страницы заранее», v1.7 e-5); its line is between the bands of ink nearest the page's middle, as no systems are known on
// a PDF's page. Nothing here turns by itself; a piece's sound turns the
// pages from outside (Workspace/PolkaPiece/PolkaPdfSound.swift).

/// The rules as plain numbers, so the tests check them without a PDF view. They are the notes' rules
/// (Scripts/score/page-turn.ts: `pagesPerView`, `viewStart`, `turnedTo`, `viewPages`, `withinView`, `halfLine`,
/// `aheadCut`, `aheadStep`), held here for PDFKit
/// as `PageRest` holds the notes' rest: the notes' pages are a web page and the PDF's are PDFKit's, and neither runs the
/// other's code (the lead's decision 25). One case table keeps the two the same: tests/contracts/page-turn.json.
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

    /// What a page holds from top to bottom (page-turn.ts `Span`): here its bands of ink, as shares of its height.
    typealias Span = (top: CGFloat, bottom: CGFloat)

    /// A band of ink thinner than this share of the page's height is no system (a page number, a rule, a speck): it is
    /// dropped before the gaps are taken, so the line lands in the gap between systems nearest the middle.
    static let thinBand: CGFloat = 0.01

    /// Where the halves of a page from `top` to `bottom` part, between its `spans`: the middle of the gap nearest the page's
    /// middle; nil where nothing parts (the page turns whole).
    static func halfLine(_ spans: [Span], top: CGFloat, bottom: CGFloat) -> CGFloat? {
        let middle = (top + bottom) / 2
        return zip(spans, spans.dropFirst()).filter { $0.1.top > $0.0.bottom }.map { ($0.0.bottom + $0.1.top) / 2 }
            .min { abs($0 - middle) < abs($1 - middle) }
    }

    /// How far down the next page shows above the `line`: to the middle of the gap after the last of its `spans` that ends
    /// above the line, no lower than the line, so nothing shows cut; the line itself when none reaches it. Nil where one
    /// crosses the line and none ends above it: the half would cut through it, so the page turns whole.
    static func aheadCut(_ spans: [Span], line: CGFloat) -> CGFloat? {
        guard let last = spans.lastIndex(where: { $0.bottom <= line }) else {
            return spans.contains { $0.top < line && $0.bottom > line } ? nil : line
        }
        guard last + 1 < spans.count else { return line }
        return min(line, (spans[last].bottom + spans[last + 1].top) / 2)
    }

    /// A «forward» (`by` 1) or a «back» (-1) with the half page ahead: forward first shows the next page's top half where it
    /// may (`ahead`), then the next page whole (`turn` 1); back from the half shows the page whole again (E-score-20).
    static func aheadStep(half: Bool, by: Int, ahead: Bool) -> (half: Bool, turn: Int) {
        if by > 0 { return half || !ahead ? (false, 1) : (true, 0) }
        if by < 0 { return half ? (false, 0) : (false, -1) }
        return (half, 0)
    }

    /// The bands of ink of a page from each row's share of ink (`rows`, top first, `inkRows`): the runs of rows darker than
    /// `ink`, as shares of the page's height, but those thinner than `thinBand`.
    static func inkSpans(_ rows: [CGFloat], ink: CGFloat = 0.01) -> [Span] {
        let count = CGFloat(rows.count)
        var spans: [Span] = []
        var start: Int?
        // A blank row after the last ends a band that reaches the page's foot.
        for (index, share) in (rows + [0]).enumerated() {
            if share > ink, start == nil { start = index }
            if share <= ink, let begun = start {
                spans.append((CGFloat(begun) / count, CGFloat(index) / count))
                start = nil
            }
        }
        return spans.filter { $0.bottom - $0.top >= thinBand }
    }

    /// Each row's share of ink on `page` drawn `width` pixels across on white, top row first: where its ink lies. The share
    /// is the row's mean darkness, which smoothing keeps however the picture is scaled (PDFKit draws the thumbnail at the
    /// screen's scale), where a count of dark pixels loses the staff lines once they are drawn thinner than a pixel.
    static func inkRows(_ page: PDFPage, box: PDFDisplayBox, width: Int = 240) -> [CGFloat] {
        let size = shown(page.bounds(for: box).size, rotation: page.rotation)
        guard size.width > 0, size.height > 0 else { return [] }
        let height = max(1, Int((CGFloat(width) * size.height / size.width).rounded()))
        guard let image = page.thumbnail(of: CGSize(width: width, height: height), for: box).cgImage,
              let context = CGContext(
                  data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
              ) else { return [] }
        let all = CGRect(x: 0, y: 0, width: width, height: height)
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(all)
        context.draw(image, in: all)
        guard let data = context.data else { return [] }
        let pixels = data.bindMemory(to: UInt8.self, capacity: width * height)
        return (0..<height).map { row in
            CGFloat((0..<width).reduce(0) { $0 + 255 - Int(pixels[row * width + $1]) }) / CGFloat(255 * width)
        }
    }

    /// The top of a page's picture down to `line` (a share of its height), the page cut at `cut` above it and its own paper,
    /// the row at the cut, carried down to the line.
    static func top(of image: UIImage, cut: CGFloat, line: CGFloat) -> UIImage {
        let size = CGSize(width: image.size.width, height: image.size.height * line)
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let shown = image.size.height * min(cut, line)
            context.cgContext.saveGState()
            context.cgContext.clip(to: CGRect(x: 0, y: 0, width: size.width, height: shown))
            image.draw(at: .zero)
            context.cgContext.restoreGState()
            guard size.height > shown, let picture = image.cgImage else { return }
            let row = min(picture.height - 1, Int(shown * image.scale))
            if let paper = picture.cropping(to: CGRect(x: 0, y: row, width: picture.width, height: 1)) {
                UIImage(cgImage: paper).draw(in: CGRect(x: 0, y: shown, width: size.width, height: size.height - shown))
            }
        }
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
    /// The view for the screen's shape (PdfViewSettings), the pages `enlarged` from their whole size: PDFKit's layout for it,
    /// and the page in view stays in view (E-score-11, E-pdf-7). With no document yet, only the layout.
    func apply(_ shown: PageViewSettings.Shown, enlarged: CGFloat = 1) {
        let whole = aheadOn != shown.ahead && ahead != nil
        aheadOn = shown.ahead
        let size: PageViewSettings.Size? = shown.turning == .pages ? shown.size : nil
        let mode = PdfTurn.mode(shown)
        guard whole || size != paging || mode != displayMode || enlarged != self.enlarged else { return }
        hideAhead()
        let inView = paging != nil ? first : currentPage.flatMap { page in document.map { $0.index(for: page) + 1 } } ?? first
        paging = size
        displayMode = mode
        self.enlarged = enlarged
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
        autoScales = false
        scaleFactor = scale
    }

    /// The zoom of the chosen size for the view shown and the room now: PDFKit's own fit of the whole view for «Страница» and
    /// «Две рядом» (its layout, its margins), across the room for «По ширине» (`PdfTurn.widthFit`), as in the whole room over a
    /// panel (`below`), and `enlarged` from it; 0 with no size or pages. While the pages scroll, PDFKit's own fit `enlarged`; 0
    /// where that is the fit itself, which PDFKit keeps by itself (`autoScales`).
    var fitted: CGFloat {
        guard bounds.width > 0, bounds.height > 0 else { return 0 }
        guard paging == nil else { return chosen * enlarged }
        let across = scaleFactorForSizeToFit
        return enlarged == 1 || !across.isFinite ? 0 : max(0, across * enlarged)
    }

    /// The zoom of the chosen size while the pages turn, not enlarged.
    private var chosen: CGFloat {
        guard let paging, let page = document?.page(at: first - 1) else { return 0 }
        let whole = scaleFactorForSizeToFit
        guard paging == .width || below > 0 else { return whole.isFinite ? max(0, whole) : 0 }
        let shown = PdfTurn.shown(page.bounds(for: displayBox).size, rotation: page.rotation)
        if paging != .width {
            let room = CGSize(width: bounds.width, height: bounds.height + below)
            return PdfTurn.fit(whole: whole, page: shown, room: bounds.size, margins: pageBreakMargins, into: room)
        }
        return PdfTurn.widthFit(whole: whole, page: shown, room: bounds.size, margins: pageBreakMargins)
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
    /// first or the last view.
    func turn(_ by: Int, whole: Bool = false) {
        guard let paging, let document, let scroll, let start = document.page(at: first - 1), by != 0 else { return }
        // One page whole: forward first shows the next one's top half over it, back from that shows the page whole again.
        let part = aheadPart()
        let half = PdfTurn.aheadStep(half: ahead != nil, by: by, ahead: part != nil)
        if half.turn == 0 {
            if half.half, let part { showAhead(part) } else { hideAhead() }
            rested()
            return
        }
        // Measured from where the view rests (`place`), a gap below the top strip, not from the scroll view's top: else
        // the first «back» at the top of a page taller than the room only moved it by the gap.
        let rest = restOffset(start, at: 0, in: scroll)
        let end = restOffset(start, at: 1, in: scroll) - rest
        let zoomedIn = zoomed
        let step = zoomedIn || whole
            ? (turn: by.signum(), top: CGFloat(0)) : PdfTurn.within(top: scroll.contentOffset.y - rest, room: scroll.bounds.height, end: end, by: by)
        guard step.turn != 0 else {
            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: rest + step.top), animated: false)
            return
        }
        let next = PdfTurn.turnedTo(first, by: step.turn, count: document.pageCount, size: paging)
        guard next != first || zoomedIn else { return }
        turned = turned || next != first
        showView(next, fraction: step.turn < 0 && next != first && !whole ? 1 : 0)
    }

    /// Where the halves of the page shown part for the half page ahead, and how far down the next page shows above the
    /// line, as shares of a page's height: only where the player keeps it on, with one page on the screen, whole (not
    /// enlarged, not zoomed in, E-score-24), and a page after it whose top shows uncut; else nil, and it turns whole.
    func aheadPart() -> (line: CGFloat, cut: CGFloat)? {
        guard aheadOn, paging == .page, enlarged == 1, !zoomed, below == 0, let document, first < document.pageCount,
              let line = PdfTurn.halfLine(bands(ofPage: first - 1), top: 0, bottom: 1),
              let cut = PdfTurn.aheadCut(bands(ofPage: first), line: line) else { return nil }
        return (line, cut)
    }

    /// The bands of ink of the page at `index` (from 0), read from a small picture of it once and then kept for the
    /// document (`inkBands`), so a turn stays instant (the spec's check 8).
    func bands(ofPage index: Int) -> [PdfTurn.Span] {
        if inkBands.document !== document { inkBands = (document, [:]) }
        if let kept = inkBands.bands[index] { return kept }
        let read = document?.page(at: index).map { PdfTurn.inkSpans(PdfTurn.inkRows($0, box: displayBox)) } ?? []
        inkBands.bands[index] = read
        return read
    }

    /// Shows the next page's top half over the page down to `part`'s line, cut where its ink parts above the line
    /// (PdfAheadView). No stroke begins on it (`aheadCovers`, PdfController.attachTurns); a touch of it is one of the paper,
    /// as anywhere on the page (PdfPaper).
    func showAhead(_ part: (line: CGFloat, cut: CGFloat)) {
        hideAhead()
        guard let document, let page = document.page(at: first - 1), let next = document.page(at: first), let host = documentView else { return }
        let shown = convert(page.bounds(for: displayBox), from: page)
        let picture = PdfTurn.top(of: next.thumbnail(of: shown.size, for: displayBox), cut: part.cut, line: part.line)
        let scale = max(host.convert(CGRect(x: 0, y: 0, width: 1, height: 1), to: self).height, 0.01)
        let half = PdfAheadView(picture, over: shown, width: bounds.width, line: part.line, page: first, scale: scale)
        half.center = host.convert(CGPoint(x: bounds.midX, y: shown.minY + half.bounds.height / 2), from: self)
        host.addSubview(half)
        ahead = half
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

    /// The pages in view whole: without the next one, whose top shows over the last (`ahead`).
    var inWhole: ClosedRange<Int> { ahead ? page...page : inView }

    /// Whether the next page's top shows over the page in view.
    var ahead: Bool { pages?.ahead != nil }

    /// How many pages the continuous document has to a row; nil while the pages turn.
    var rows: Int? { pages.flatMap { $0.paging == nil ? ($0.displayMode == .twoUpContinuous ? 2 : 1) : nil } }

    /// Whether a pinch has zoomed the pages in from the chosen size, for «Вернуть размер».
    var zoomed: Bool { pages?.zoomed ?? false }

    /// Whether the musician turned a page since the pages came on the screen (`BarPdfView.turned`).
    var turned: Bool { pages?.turned ?? false }

    /// Turns the pages `by` views (the arrows, the keys, the pedals, the swipes, VoiceOver; `whole`, BarPdfView.turn), never
    /// while a stroke is being written, so the stroke stays on the page it was begun on (#521 10, as the notes' swipes; E-pdf-6).
    func turn(_ by: Int, whole: Bool = false) {
        guard !ink.down else { return }
        pages?.turn(by, whole: whole)
    }

    /// Opens the view that begins with `page`, chosen by the musician; never while a stroke is being written, as a turn.
    func turn(to page: Int) {
        guard !ink.down else { return }
        pages?.turned = true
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
        pageTurns.attach(to: view, swipes: true, edgeZone: nil)
        pageTurns.swipes = { [weak self, weak view] in
            guard let self, let view else { return false }
            return view.paging != nil && !view.zoomed && !view.wide && !self.ink.down
        }
        pageTurns.restores = { [weak view] in view?.paging != nil }
        pageTurns.turned = { [weak self] by in self?.turn(by, whole: true) }
        pageTurns.restored = { [weak self] in self?.restoreSize() }
        view.paper.takes = { [weak self] type in self?.ink.leaves(type) ?? true }
        // No stroke begins on the next page's top half shown over the page.
        ink.refuses = { [weak view] point in view?.aheadCovers(point) ?? false }
        view.pageKeys.turns = { [weak view] in view?.paging != nil }
        view.pageKeys.turned = { [weak self] by in self?.turn(by) }
        view.rested = { [weak self, weak view] in
            if let shown = view?.pagesShown { self?.shown(first: shown.first, last: shown.last) }
            self?.rested()
        }
        if let pan = view.scroll?.panGestureRecognizer { pageTurns.follow(pan) }
    }
}
