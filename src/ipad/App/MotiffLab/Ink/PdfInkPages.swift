import PDFKit
import UIKit

/// How the strokes on one page of a PDF look, in the page's own coordinates (E-pdf-61, E-stylus-64). Each is InkOutline's shape,
/// as the stroke looked while it was written (#479 item 7). All the highlighter's lie under the pen's, whatever came first: drawn
/// opaque together, each in its colour, then laid on the page once at the highlighter's alpha, so where strokes overlap the colour
/// is as light as anywhere else (#479 item 9). The pen's are each in its ink with its pressure, through the pencil's grain, tiled
/// from the page's top left corner as the stroke written was.
struct PdfInkLook {
    private struct Line {
        let outline: InkPaint.Outline
        /// What the outline covers, and a little round it.
        let place: CGRect
        let marker: Bool
    }

    /// The strokes' ids, in their order.
    let ids: [String]
    private let lines: [String: Line]
    private let box: CGRect

    /// `known`: how the page's strokes looked before; those it has are not outlined anew.
    init(_ strokes: [DocumentStroke], in box: CGRect, known: PdfInkLook? = nil) {
        ids = strokes.map(\.id)
        self.box = box
        lines = Dictionary(strokes.map { ($0.id, known?.lines[$0.id] ?? Self.line($0, in: box)) }) { first, _ in first }
    }

    // The page is paper in both appearances, so the inks are the daylight ones.
    private static func line(_ stroke: DocumentStroke, in box: CGRect) -> Line {
        let marker = stroke.tool == "highlighter"
        let path = InkOutline.path(stroke.samples(in: box), radius: stroke.radius(in: box), followsPressure: !marker)
        let colour = (marker ? InkPaint.marker(stroke.colour) : InkPaint.pen(stroke.colour)).uiColor.cgColor
        return Line(outline: InkPaint.Outline(path: path, colour: colour), place: path.boundingBoxOfPath.insetBy(dx: -2, dy: -2), marker: marker)
    }

    /// The part of the page that looks otherwise than in `other`: where the strokes lie that only one of the two has; null for none.
    func changed(from other: PdfInkLook?) -> CGRect {
        let gone = other?.lines.filter { lines[$0.key] == nil }.map(\.value.place) ?? []
        let come = lines.filter { other?.lines[$0.key] == nil }.map(\.value.place)
        return (gone + come).reduce(.null) { $0.union($1) }
    }

    /// Whether any stroke lies in the part of the page.
    func touches(_ part: CGRect) -> Bool {
        lines.values.contains { $0.place.intersects(part) }
    }

    /// Draws the strokes in `part` of the page, the context being in the page's coordinates.
    func draw(_ part: CGRect, in context: CGContext) {
        let here = ids.compactMap { lines[$0] }.filter { $0.place.intersects(part) }
        guard !here.isEmpty else { return }
        context.saveGState()
        // No larger a layer than the strokes need.
        context.clip(to: here.reduce(CGRect.null) { $0.union($1.place) }.intersection(part))
        let marker = here.filter(\.marker), pen = here.filter { !$0.marker }
        if !marker.isEmpty { InkPaint.fill(marker.map(\.outline), alpha: PenSizes.highlighterAlpha, grain: nil, in: context) }
        // The page's coordinates run up from its bottom edge: the first tile's bottom is a tile below the top.
        let grain = (origin: CGPoint(x: box.minX, y: box.maxY - InkPaint.tile), tile: InkPaint.tile)
        if !pen.isEmpty { InkPaint.fill(pen.map(\.outline), alpha: 1, grain: grain, in: context) }
        context.restoreGState()
    }
}

extension PDFPage {
    /// The page's size as it is shown, turned as it is (`rotation`), in its own points. `transform(for:)` leaves the turn out.
    var shownSize: CGSize {
        let size = bounds(for: .cropBox).size
        return rotation % 180 == 0 ? size : CGSize(width: size.height, height: size.width)
    }

    /// From the page's own coordinates, up from its bottom before it is turned, to those of a view that shows the page whole, `size` big.
    func shown(in size: CGSize) -> CGAffineTransform {
        let box = bounds(for: .cropBox), whole = shownSize
        guard box.width > 0, box.height > 0 else { return .identity }
        let turned = switch (rotation % 360 + 360) % 360 {
        case 90: CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: -box.minY, ty: -box.minX)
        case 180: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: box.maxX, ty: -box.minY)
        case 270: CGAffineTransform(a: 0, b: -1, c: -1, d: 0, tx: box.maxY, ty: box.maxX)
        default: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -box.minX, ty: box.maxY)
        }
        return turned.concatenating(CGAffineTransform(scaleX: size.width / whole.width, y: size.height / whole.height))
    }
}

/// The strokes over the pages of a PDF, kept only in memory: the PDF is never written back, the strokes live in the project. PDFKit
/// lays a view of ours over each page near the screen (`PDFPageOverlayViewProvider`), and that view draws them as sharp as the
/// screen is, at any zoom: an annotation's own drawing PDFKit makes at one pixel for a point of the page, and stretches it.
/// `put` alone changes what a page has, and only the part of it that changed is drawn again, so an eraser that leaves hundreds of
/// pieces does not hold the app (E-pdf-61).
@MainActor
final class PdfInkPages: NSObject, PdfOver {
    private var looks: [PDFPage: PdfInkLook] = [:]
    private let views = NSMapTable<PDFPage, PdfInkView>.weakToWeakObjects()
    private var waits = false

    /// Draws `strokes` on the page in place of those it shows.
    func put(_ strokes: [DocumentStroke], on page: PDFPage) {
        let before = looks[page]
        guard before?.ids ?? [] != strokes.map(\.id) else { return }
        looks[page] = strokes.isEmpty ? nil : PdfInkLook(strokes, in: page.bounds(for: .cropBox), known: before)
        views.object(forKey: page)?.look = looks[page]
    }

    /// Another document: nothing is drawn yet.
    func clear() {
        looks = [:]
    }

    func look(of page: PDFPage) -> PdfInkLook? { looks[page] }

    func lies(on page: PDFPage) -> Bool { looks[page] != nil }

    func draw(over page: PDFPage, size: CGSize, in context: CGContext) {
        context.saveGState()
        context.concatenate(page.shown(in: size))
        looks[page]?.draw(page.bounds(for: .cropBox), in: context)
        context.restoreGState()
    }

    /// The page's view over it, while the page is near the screen.
    func view(over page: PDFPage) -> PdfInkView? { views.object(forKey: page) }

    /// The strokes are drawn as sharp as the pages now show once the fingers that pinch have let go, stretched till then.
    func placed() {
        guard !waits else { return }
        waits = true
        RunLoop.main.perform(inModes: [.default]) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.waits = false
                self.views.objectEnumerator()?.allObjects.compactMap { $0 as? PdfInkView }.forEach { $0.setNeedsLayout() }
            }
        }
    }

    func pdfView(_ view: PDFView, overlayViewFor page: PDFPage) -> UIView? {
        let over = PdfInkView(page: page, in: view)
        over.look = looks[page]
        views.setObject(over, forKey: page)
        return over
    }
}

/// The strokes over one page: tiles, each a picture as sharp as the screen. Only those with ink near what is seen have one, so what a page
/// zoomed in takes in memory and time goes by the screen, not by the page (E-pdf-61).
final class PdfInkView: UIView {
    /// A tile's side and the page's longer side at most, in the screen's pixels.
    private static let tile: CGFloat = 1_024, most: CGFloat = 8_192

    var look: PdfInkLook? {
        didSet {
            let part = look?.changed(from: oldValue) ?? oldValue?.changed(from: nil) ?? .null
            guard !part.isNull else { return }
            let place = part.applying(toView)
            for tile in tiles where tile.frame.intersects(place) {
                tile.inked = has(tile.frame)
                tile.setNeedsDisplay(convert(place, to: tile))
            }
            follow()
        }
    }

    private let page: PDFPage
    private weak var pages: PDFView?
    private var scrolls: NSKeyValueObservation?
    private(set) var tiles: [Tile] = []
    /// The size and the sharpness the tiles are laid for.
    private var laid: (size: CGSize, sharpness: CGFloat) = (.zero, 0)
    /// From the page's coordinates to this view's.
    private var toView: CGAffineTransform { page.shown(in: bounds.size) }

    init(page: PDFPage, in pages: PDFView) {
        self.page = page
        self.pages = pages
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("made in code") }

    override func layoutSubviews() {
        super.layoutSubviews()
        sharpen()
        follow()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        scrolls = window == nil ? nil : pages?.scroll?.observe(\.contentOffset) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.follow() }
        }
        setNeedsLayout()
    }

    /// Gives a picture to the tiles with ink that are seen or about to be, and takes it from those a screen away: a sheet that goes by
    /// a part of itself still shows them on its way.
    private func follow() {
        guard let scroll = pages?.scroll, let side = tiles.first?.bounds.width else { return }
        let seen = convert(scroll.bounds, from: scroll)
        let near = seen.insetBy(dx: -side / 4, dy: -side / 4), far = seen.insetBy(dx: -seen.width, dy: -seen.height)
        for tile in tiles { tile.shows(tile.inked && tile.frame.intersects(tile.isHidden ? near : far)) }
    }

    /// Lays the tiles so that a pixel of theirs is one of the screen's, if they are not.
    private func sharpen() {
        guard let pages, bounds.width > 0, bounds.height > 0 else { return }
        let wanted = traitCollection.displayScale * pages.scaleFactor * page.shownSize.width / bounds.width
        let sharpness = min(wanted, Self.most / max(bounds.width, bounds.height))
        guard sharpness > 0, laid.size != bounds.size || abs(sharpness - laid.sharpness) > sharpness / 100 else { return }
        laid = (bounds.size, sharpness)
        tiles.forEach { $0.removeFromSuperview() }
        let side = Self.tile / sharpness
        tiles = stride(from: 0, to: bounds.height, by: side).flatMap { y in
            stride(from: 0, to: bounds.width, by: side).map { x in
                Tile(frame: CGRect(x: x, y: y, width: side, height: side).intersection(bounds), sharpness: sharpness) { [weak self] in self?.paint($0) }
            }
        }
        for tile in tiles {
            tile.inked = has(tile.frame)
            addSubview(tile)
        }
    }

    /// Whether there is ink in `part` of this view.
    private func has(_ part: CGRect) -> Bool {
        look?.touches(part.applying(toView.inverted())) == true
    }

    /// Draws `part` of this view, the context being in its coordinates.
    private func paint(_ part: CGRect) {
        guard let look, let context = UIGraphicsGetCurrentContext() else { return }
        context.concatenate(toView)
        look.draw(part.applying(toView.inverted()), in: context)
    }

    final class Tile: UIView {
        /// Whether the page has ink here.
        fileprivate(set) var inked = false
        private let sharpness: CGFloat
        private let ink: (CGRect) -> Void

        init(frame: CGRect, sharpness: CGFloat, ink: @escaping (CGRect) -> Void) {
            self.sharpness = sharpness
            self.ink = ink
            super.init(frame: frame)
            isOpaque = false
            backgroundColor = .clear
            isUserInteractionEnabled = false
            contentScaleFactor = sharpness
            isHidden = true
        }

        /// Shown, it is drawn whole; hidden, it has no picture in memory.
        fileprivate func shows(_ shown: Bool) {
            guard shown == isHidden else { return }
            isHidden = !shown
            if shown { setNeedsDisplay() } else { layer.contents = nil }
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("made in code") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            // UIKit gives a view the screen's own as it comes on it.
            if contentScaleFactor != sharpness { contentScaleFactor = sharpness }
        }

        override func draw(_ rect: CGRect) {
            UIGraphicsGetCurrentContext()?.translateBy(x: -frame.minX, y: -frame.minY)
            ink(rect.offsetBy(dx: frame.minX, dy: frame.minY))
        }
    }
}
