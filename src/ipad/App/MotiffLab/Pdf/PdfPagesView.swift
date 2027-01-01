import PDFKit
import SwiftUI
import UIKit

/// Where a PDF's page brought to the top rests (#495 UX-12), as the notes' pages do (`showPage` of the score page,
/// ipad-page/page-navigation.ts): a gap of `space.lg` below the top strip, whose bottom edge is the top of the pages' view
/// since v1.7 e-2 («Пюпитр»); the first page at the top of the document rests below PDFKit's own page break
/// (`PdfPages.margins`). The rules are plain numbers, so the tests check them without a PDF view.
enum PageRest {
    /// The gap between the top strip and a page at the top of the view, as on the notes.
    static var gap: CGFloat { PolkaSpace.lg }

    /// The scroll offset that brings a page whose top is at `page` in the content to `pageTop`, within what the scroll
    /// view can reach: from `lowest` (its top) to `highest` (its end).
    static func offset(page: CGFloat, pageTop: CGFloat, lowest: CGFloat, highest: CGFloat) -> CGFloat {
        min(max(page - pageTop, lowest), max(lowest, highest))
    }
}

extension PDFView {
    /// The scroll view PDFKit lays the pages in: what the pen leaves the scrolling to and the page turns follow.
    var scroll: UIScrollView? { subviews.compactMap { $0 as? UIScrollView }.first }
}

/// PDFKit's view of the pages, between the strips of «Пюпитр» (v1.7 e-2; before, under the bar that floated over them,
/// #495 UX-12). PDFKit scrolls a page it goes to up to the top of its view, flush with the top strip: this view brings a
/// page to rest a gap below it itself, at the place the notes bring theirs to, and keeps the place the player left. In «По
/// страницам» it shows one view at a time and turns it (PdfPaging.swift, v1.7 e-4).
final class BarPdfView: PDFView {
    /// How the pages show (PdfPaging.swift): the size while they turn one view at a time, nil while they scroll as one
    /// document; and how much larger than whole. Written only by `apply`.
    var paging: PageViewSettings.Size?
    var enlarged: CGFloat = 1
    /// The white at the side of every page that goes past the room's edges beside a panel (`PdfWhites`), a share of the page's
    /// width. Written only by `apply`.
    var white: CGFloat = 0
    /// The first page of the view shown while the pages turn, from 1. Written only by `showView`.
    var first = 1
    /// The two pages one takes the place of, and whether the musician turned a page. Written only by `apply` and the turns.
    var pair = PdfPair()
    /// «Половина страницы заранее» (PdfPaging.swift, v1.7 e-5): whether the player keeps it, and the next page's top half
    /// shown over the page now. Written only by `apply`, and by `showAhead` and `hideAhead`.
    var aheadOn = false
    var ahead: PdfAheadView?
    /// What shows of the next pages, made ready while the one in view is at rest (`makeAhead`).
    let halves = PdfHalves()
    /// What stands between two pages side by side (`divide`).
    let divider = PdfDivider()
    /// A touch of a page, which is paper (canvas PS-14), and whether Escape does what it does (while the panels are away):
    /// the pages take the keys for it, scrolling too.
    let paper = SheetTouch()
    var leaves = false { didSet { if leaves, !oldValue { focusPages() } } }
    /// Something of the piece stands over the pages (a recording): they take no keys and no pedals until they are seen again,
    /// and then have them back (E-recscreen-24).
    var covered = false {
        didSet {
            guard covered != oldValue else { return }
            if covered { resignFirstResponder() } else { focusPages() }
        }
    }
    /// The pages brought to a place have come to rest there (`place`): a turn is done but for PDFKit's own drawing.
    var rested: () -> Void = {}
    /// The page-turn keys and pedals, while the pages turn (PdfController.attachTurns), and the stylus's steps.
    let pageKeys = PageTurnKey(typing: { Typing.shared.focus.editing })
    override var undoManager: UndoManager? { pageKeys.steps }
    /// Where the pages rest and are to rest (PdfRests.swift).
    var rests = PdfRests()

    /// Where a page's top rests, from the top of the view.
    private var pageTop: CGFloat { PageRest.gap }

    /// Brings the page's top to rest under the top strip, once the pages are laid out: on opening, after PDF | Notes, after a
    /// turn of the iPad and from the Contents. While the pages turn, the view that holds the page.
    func rest(on page: PDFPage) {
        if paging != nil, let document {
            showView(document.index(for: page) + 1)
            return
        }
        rest(on: page, at: 0)
    }

    /// Brings `page` to rest under the top strip `fraction` down it (0 its top, 1 its end), once the pages are laid out.
    func rest(on page: PDFPage, at fraction: CGFloat) {
        holdUntilPlaced()
        rests.waiting = (page, fraction)
        rests.height = nil
        setNeedsLayout()
    }

    /// Shows the PDF loaded again (a page photographed again, `PhotoReadingPanel`) in place of the pages shown, `page` (from
    /// 1) brought under the top strip; the document shown already stays as it is. Before, the old pages stayed in view, and the
    /// ink and the bookmarks' tabs went onto the document loaded again, which was not shown.
    func show(_ document: PDFDocument, at page: Int) {
        guard self.document !== document else { return }
        self.document = document
        autoScales = true
        if let start = document.page(at: max(0, min(page, document.pageCount) - 1)) { rest(on: start) }
    }

    /// Comes back to where the player left the pages (PDF | Notes, #511 section 10): the zoom they chose, then the page and the
    /// place on it under the top strip, once the pages are laid out.
    func comeBack(to state: PdfViewState) {
        guard let page = document?.page(at: state.page - 1) else { return }
        // While the pages turn: the view that holds the page, at the chosen size, the place on it kept («По ширине»).
        if paging != nil {
            showView(state.page, fraction: CGFloat(state.place.fraction))
            return
        }
        holdUntilPlaced()
        rests.returning = (state.zoom ?? (enlarged == 1 ? nil : 1), state.left)
        rests.height = nil
        rests.waiting = (page, CGFloat(state.place.fraction))
        setNeedsLayout()
    }

    /// Where the pages are now: the page under the top strip and how far down it, how far across, and the zoom as a share of the
    /// zoom chosen for them (nil while they are at it, and while the pages turn, each view at the chosen size); nil before they are
    /// laid out. While the pages turn only the view's first page is laid out, so the place is on it.
    func viewState() -> PdfViewState? {
        guard let scroll, let document, scroll.contentSize.height > 0 else { return nil }
        let laidOut = paging != nil ? [first - 1] : Array(0..<document.pageCount)
        let spans = laidOut.compactMap { index -> AnchorSpan? in
            guard let page = document.page(at: index) else { return nil }
            let box = pageFrame(page, in: scroll)
            return AnchorSpan(key: Double(index + 1), top: Double(box.minY), bottom: Double(box.maxY))
        }
        guard let place = ViewAnchor.at(Double(scroll.contentOffset.y + pageTop), in: spans) else { return nil }
        let fit = scaleFactorForSizeToFit * enlarged
        let kept = autoScales || fit <= 0 || paging != nil || abs(scaleFactor - fit) < fit / 100
        let zoom: Double? = kept ? nil : Double(scaleFactor / fit)
        return PdfViewState(place: place, left: Double(scroll.contentOffset.x / max(scroll.contentSize.width, 1)), zoom: zoom)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        takeHoldsOff()
        guard let scroll, bounds.height > 0, scroll.contentSize.height > 0 else { return }
        // A new size (PDFKit fitting the pages as the screen settles, a turn of the iPad) keeps the page brought under the
        // top strip there while it is still the page in view; while the pages turn it always is.
        if rests.waiting == nil, let placed = rests.placed, placed.size != bounds.size, paging != nil || currentPage == placed.page {
            rests.waiting = (placed.page, placed.fraction)
        } else if rests.waiting == nil, enlarged != 1, let placed = rests.placed, placed.size != bounds.size, let currentPage {
            // Enlarged, the pages scrolled on are fitted here too: PDFKit fits only what is not.
            rests.waiting = (currentPage, 0)
        }
        // A new size shows the page whole (E-score-23): the next page's top half was laid for the old one.
        if let placed = rests.placed, placed.size != bounds.size {
            hideAhead()
            way.stop()
        }
        guard let next = rests.waiting else { return }
        rests.waiting = nil
        // While the pages turn, the view is fitted here, once it has the room's size (opening, PDF | Notes, a turn of the
        // iPad): fitted before, it was fitted to no size at all.
        if paging != nil || rests.returning == nil { fit() }
        let (page, fraction) = (next.page, next.fraction)
        // The zoom the player left first, so the page is placed at that zoom on the next pass.
        if let zoom = rests.returning?.zoom {
            rests.returning?.zoom = nil
            let fit = scaleFactorForSizeToFit * enlarged
            if fit > 0 {
                autoScales = false
                scaleFactor = min(max(fit * CGFloat(zoom), minScaleFactor), maxScaleFactor)
            }
            rests.waiting = (page, fraction)
            setNeedsLayout()
            return
        }
        // After this pass: PDFKit scrolls to its current page as it lays out.
        DispatchQueue.main.async { [weak self] in self?.place(page, fraction: fraction) }
    }

    /// A page's frame in the scroll view's content.
    func pageFrame(_ page: PDFPage, in scroll: UIScrollView) -> CGRect {
        scroll.convert(convert(page.bounds(for: displayBox), from: page), from: self)
    }

    /// The scroll offset at which `page` rests under the top strip `fraction` down it (`PageRest`), within what the scroll
    /// view reaches; where a view turned rests, and what a turn measures from.
    func restOffset(_ page: PDFPage, at fraction: CGFloat, in scroll: UIScrollView) -> CGFloat {
        let lowest = -scroll.adjustedContentInset.top
        let highest = scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height
        let box = pageFrame(page, in: scroll)
        return PageRest.offset(page: box.minY + fraction * box.height, pageTop: pageTop, lowest: lowest, highest: highest)
    }

    /// The first place is reached a pass after PDFKit lays the pages out, at their first page: until then they stay out of
    /// sight (#533 6), so PDF | Notes never shows page 1 before the page it opens at.
    private func holdUntilPlaced() {
        if rests.placed == nil { alpha = 0 }
    }

    private func place(_ page: PDFPage, fraction: CGFloat) {
        defer { alpha = 1 }
        guard let scroll else {
            go(to: page)
            return
        }
        // At the zoom just fitted (`layoutSubviews`).
        if paging != nil || enlarged != 1 { layoutIfNeeded() }
        holdMiddle()
        let fraction = underTheStrip(page, fraction, in: scroll)
        let y = restOffset(page, at: fraction, in: scroll)
        // A view of the pages turned stands at its left, wherever a pinch had taken it; pages enlarged past the room, at their
        // middle, their margins out of it on both sides.
        var x = paging != nil || enlarged != 1
            ? max(-scroll.adjustedContentInset.left, (scroll.contentSize.width - scroll.bounds.width) / 2) : scroll.contentOffset.x
        if let left = rests.returning?.left {
            rests.returning = nil
            x = min(max(CGFloat(left) * scroll.contentSize.width, 0), max(0, scroll.contentSize.width - scroll.bounds.width))
        }
        scroll.setContentOffset(CGPoint(x: x, y: y), animated: false)
        rests.placed = (page, fraction, bounds.size)
        takeLinksOff()
        divide()
        makeAhead()
        (pageOverlayViewProvider as? PdfOver)?.placed()
        rested()
    }

    // The page-turn keys and pedals while the pages turn (`pageKeys`, PdfPaging.swift `focusPages`), as the notes' web
    // view takes them (TurningWebView).
    override var canBecomeFirstResponder: Bool { !covered }

    override var keyCommands: [UIKeyCommand]? {
        let turns = pageKeys.commands(super.keyCommands, action: #selector(turnKey(_:))) + pageKeys.stepCommands(back: #selector(backKey), again: #selector(againKey))
        return leaves ? PageTurnKey.leaveCommands(#selector(leaveKey(_:))) + turns : turns
    }

    @objc private func turnKey(_ command: UIKeyCommand) {
        pageKeys.press(command)
    }

    @objc private func backKey() {
        pageKeys.stepped(back: true)
    }

    @objc private func againKey() {
        pageKeys.stepped(back: false)
    }

    @objc private func leaveKey(_ command: UIKeyCommand) {
        paper.touched(.zero, false)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        focusPages()
    }

    // Every gesture of the app is on this view or on its scroll view, so a touch goes no deeper: PDFKit's own view of the
    // document would select the words printed on the page (`takeHoldsOff`).
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        guard let hit, let scroll, hit.isDescendant(of: scroll) else { return hit }
        return scroll
    }
}

/// A bookmarked page's tab: a carmine strip on the page's right edge at 6% from the top, drawn by PDFKit with the page and
/// kept only in memory (the PDF is never written back; the bookmarks live in the project).
final class BookmarkTab: PDFAnnotation {
    private var fill = UIColor.systemRed.cgColor
    private var radius: CGFloat = 2

    init(on page: PDFPage) {
        let box = page.bounds(for: .cropBox)
        let width = max(6, box.width * 0.016)
        let height = width * 3.2
        let bounds = CGRect(x: box.maxX - width, y: box.maxY - box.height * 0.06 - height, width: width, height: height)
        super.init(bounds: bounds, forType: .square, withProperties: nil)
        // The page is paper in both appearances, so the tab takes the daylight red of the kit's pen.
        fill = PolkaPen.red.uiColor.cgColor
        radius = min(width / 2, PolkaRadius.xs)
        shouldDisplay = true
        shouldPrint = false
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func draw(with box: PDFDisplayBox, in context: CGContext) {
        context.saveGState()
        let path = UIBezierPath(roundedRect: bounds, byRoundingCorners: [.topLeft, .bottomLeft], cornerRadii: CGSize(width: radius, height: radius))
        context.addPath(path.cgPath)
        context.setFillColor(fill)
        context.fillPath()
        context.restoreGState()
    }
}

/// The pages on white paper, each at its own proportions and as large as the room lets them be (canvas PS-09, PS-16), as
/// `shown` says (PdfPaging.swift): one view at a time while they turn, else one continuously scrolling document, one page
/// or two to a row; PDFKit draws pages as they come near and lets go of them when far. A
/// touch of a page is `touched`'s, as Escape is while the panels round the pages are `away`.
struct PdfPages: UIViewRepresentable {
    let document: PDFDocument
    /// How the pages show in the room (PdfViewSettings), and how much larger than whole.
    let shown: PageViewSettings.Shown
    let enlarged: CGFloat
    /// A panel is open beside the pages (`PdfPair`).
    let beside: Bool
    /// The white at the side of every page (`PdfWhites`), 0 where it is to stay in the room.
    var white: CGFloat = 0
    let controller: PdfController
    let away: Bool
    var covered = false
    let touched: () -> Void

    /// The paper round a page (PS-09, PS-14): the least, so that two side by side are as high as the whole screen.
    static let margins = UIEdgeInsets(top: PolkaSpace.xs, left: PolkaSpace.xs, bottom: PolkaSpace.xs, right: PolkaSpace.xs)

    func makeCoordinator() -> Coordinator { Coordinator(controller: controller) }

    func makeUIView(context: Context) -> BarPdfView {
        let view = BarPdfView()
        view.displayDirection = .vertical
        view.apply(shown, beside: beside, enlarged: enlarged, white: white)
        view.displaysPageBreaks = true
        view.pageShadowsEnabled = false
        view.pageBreakMargins = Self.margins
        view.backgroundColor = .polka(PolkaPalette.paper)
        // Before the document: PDFKit asks for what lies over a page as it lays the page out.
        view.pageOverlayViewProvider = controller.inkPages
        view.document = document
        view.autoScales = true
        controller.view = view
        controller.attachTurns(to: view)
        view.addGestureRecognizer(view.paper)
        context.coordinator.watch(view)
        // Out of SwiftUI's update (#675): attaching the pen puts away the colour bar's tool, a published value; nothing if
        // the screen has gone by then.
        DispatchQueue.main.async { [weak controller, weak view] in
            if let controller, let view { controller.attach(to: view) }
        }
        // The place the player left the pages at, or the line or the page PDF | Notes landed on, once the pages are laid out.
        if let start = controller.start { view.open(at: start) } else if let start = document.page(at: controller.startPage - 1) { view.rest(on: start) }
        return view
    }

    func updateUIView(_ view: BarPdfView, context: Context) {
        view.covered = covered
        view.leaves = away
        view.paper.touched = { _, held in if !held { touched() } }
        view.show(document, at: controller.startPage)
        // Draws nothing again by itself: this runs at every turn, and what is marked is drawn as it is marked (`markPages`).
        view.apply(shown, beside: beside, enlarged: enlarged, white: white)
    }

    @MainActor
    final class Coordinator: NSObject {
        let controller: PdfController
        private weak var view: PDFView?

        init(controller: PdfController) {
            self.controller = controller
        }

        func watch(_ view: PDFView) {
            self.view = view
            NotificationCenter.default.addObserver(self, selector: #selector(pageChanged), name: .PDFViewPageChanged, object: view)
            NotificationCenter.default.addObserver(self, selector: #selector(pageChanged), name: .PDFViewVisiblePagesChanged, object: view)
            NotificationCenter.default.addObserver(self, selector: #selector(scaleChanged), name: .PDFViewScaleChanged, object: view)
        }

        @objc private func scaleChanged() {
            (view as? BarPdfView)?.holdMiddle()
            controller.inkPages.placed()
        }

        /// PDFKit says so while SwiftUI updates the view too (a document shown again, the iPad turned: `updateUIView`), so
        /// the page in view is told on the next turn of the main queue, out of the update (#675).
        @objc func pageChanged(_ notification: Notification) {
            DispatchQueue.main.async { [weak self] in self?.tellPage() }
        }

        private func tellPage() {
            guard let view, let document = view.document else { return }
            (view as? BarPdfView)?.takeLinksOff()
            if let shown = (view as? BarPdfView)?.pagesShown {
                controller.shown(first: shown.first, last: shown.last)
                return
            }
            guard let page = view.currentPage ?? view.visiblePages.first else { return }
            let row = PdfTurn.row(of: document.index(for: page) + 1, across: view.displayMode == .twoUpContinuous ? 2 : 1, count: document.pageCount)
            controller.shown(first: row.lowerBound, last: row.upperBound)
        }
    }
}
