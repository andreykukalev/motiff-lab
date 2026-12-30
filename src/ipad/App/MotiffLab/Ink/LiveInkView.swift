import SwiftUI
import UIKit

/// The stroke being written, over the page, and the strokes just written until the page has drawn them as kept. Each is
/// InkOutline's shape in its ink, the pencil's with the grain the page gives its pencil (Web/grain.png, tiled from the
/// page's top left corner), the highlighter's opaque on a layer as translucent as the page's highlighter layer. The eraser is
/// a ring under the tip (canvas ST-16).
final class LiveInkView: UIView {
    struct Style {
        var colour: UIColor
        /// The stroke's half-thickness at pressure 0.5, in this view's points.
        var radius: Double
        var followsPressure: Bool
        /// The layer's alpha: the highlighter's, else 1.
        var alpha: CGFloat = 1
        /// Where the page's grain tiles start and how big a tile is, in this view's points; nil for no grain.
        var grain: (origin: CGPoint, tile: CGFloat)?
        /// Where the stroke ends as it leaves it, in this view's points: the PDF's page it began on; nil for the whole view.
        var edge: CGRect?

        /// The stroke up to that edge.
        func cut(_ samples: [InkSample]) -> [InkSample] {
            edge.map { InkSample.within($0, samples) } ?? samples
        }
    }

    private struct Drawn {
        var path: CGPath
        var style: Style
    }

    private var current: Drawn?
    private var pending: [Drawn] = []
    /// The part of the view the stroke's newest points covered at the last draw, drawn again with the next ones.
    private var tail = CGRect.null

    /// The eraser's ring, and where a stroke would begin under the stylus over the glass, on layers of their own, which move without
    /// a drawing.
    private let ring = CAShapeLayer()
    private let dot = CAShapeLayer()
    /// The view came to a window, or left it.
    var inWindow: (UIWindow?) -> Void = { _ in }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isOpaque = false
        backgroundColor = .clear
        ring.fillColor = UIColor(PolkaColor.page).withAlphaComponent(PolkaStylusMeasure.eraserFill).cgColor
        ring.strokeColor = UIColor(PolkaColor.controlBorder).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)).cgColor
        ring.lineWidth = PolkaMeasure.controlBorderWidth
        ring.isHidden = true
        layer.addSublayer(ring)
        dot.isHidden = true
        layer.addSublayer(dot)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        inWindow(window)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    /// The stroke being written, drawn again where its newest points are (only there the outline changes).
    func show(_ samples: [InkSample], style: Style) {
        guard !samples.isEmpty else { return }
        if !dot.isHidden { dot.isHidden = true }
        let path = InkOutline.path(samples, radius: style.radius, followsPressure: style.followsPressure)
        let starting = current == nil || samples.count <= Self.tailPoints
        current = Drawn(path: path, style: style)
        let reach = CGFloat(style.radius * 1.5) + 2
        let newest = samples.suffix(Self.tailPoints)
            .reduce(CGRect.null) { $0.union(CGRect(origin: $1.point, size: .zero)) }
            .insetBy(dx: -reach, dy: -reach)
        setNeedsDisplay(starting ? path.boundingBoxOfPath.insetBy(dx: -reach, dy: -reach) : newest.union(tail))
        tail = newest
    }

    /// The newest points whose part of the outline changes as the next come: eased thickness, curve and round end.
    private static let tailPoints = 6

    /// The stroke is written: it stays until the page draws it as kept.
    func finish() {
        if let current { pending.append(current) }
        current = nil
        tail = .null
    }

    /// The oldest stroke written is on the page now (or was not kept): it goes from here.
    func dropOldest() {
        guard !pending.isEmpty else { return }
        let gone = pending.removeFirst()
        setNeedsDisplay(gone.path.boundingBoxOfPath.insetBy(dx: -2, dy: -2))
    }

    /// The stroke being written goes, unkept (a second finger came, or the touch was cancelled).
    func clear() {
        if let current { setNeedsDisplay(current.path.boundingBoxOfPath.insetBy(dx: -2, dy: -2)) }
        current = nil
        tail = .null
    }

    /// The eraser, `size` wide, is at `point`; nil: it lifted.
    func erases(at point: CGPoint?, size: CGFloat = PolkaBehavior.eraserSize) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.isHidden = point == nil
        if let point {
            // Its outer edge is where the eraser ends.
            let side = size - PolkaMeasure.controlBorderWidth
            if ring.path?.boundingBox.width != side { ring.path = Self.circle(side) }
            ring.position = point
        }
        CATransaction.commit()
    }

    private static func circle(_ side: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), transform: nil)
    }

    /// The stylus is over `point` of the glass, and a stroke there would look so; nil: it is not, or would write nothing.
    func hovers(_ look: InkHover.Look?, at point: CGPoint) {
        guard case .stroke(let style)? = look else {
            dot.isHidden = true
            return erases(at: look == nil ? nil : point)
        }
        erases(at: nil)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dot.path = Self.circle(2 * style.radius)
        dot.fillColor = style.colour.withAlphaComponent(style.alpha).cgColor
        dot.position = point
        dot.isHidden = false
        CATransaction.commit()
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        for drawn in pending + [current].compactMap({ $0 }) {
            InkPaint.fill([InkPaint.Outline(path: drawn.path, colour: drawn.style.colour.cgColor)], alpha: drawn.style.alpha, grain: drawn.style.grain, in: context)
        }
    }
}

/// How strokes' outlines are painted, live and on a PDF's page alike: in their ink, opaque together in one layer, through
/// the pencil's grain where it has one, the layer laid at its alpha (one flat band for the highlighter's strokes).
enum InkPaint {
    /// The grain of the pencil, as the score page tiles it over its pencil marks (Web/grain.png: white whose alpha is the
    /// grain, the same top to bottom and bottom to top, so a page drawn upside down shows the same grain).
    static let grain: CGImage? = Bundle.main.url(forResource: "grain", withExtension: "png", subdirectory: "Web")
        .flatMap { UIImage(contentsOfFile: $0.path)?.cgImage }

    /// A tile of grain, in the page's own units: the score page's 48 pixels, and as much of a PDF's page.
    static let tile: CGFloat = 48

    /// A colour of the marker, by its name in the project file, in the kit's marker colours (`color.marker`): forest the green,
    /// amber and any other name the yellow.
    static func marker(_ name: String) -> PolkaRGBA {
        switch name {
        case "blue": PolkaMarker.blue
        case "pink": PolkaMarker.pink
        case "forest": PolkaMarker.green
        default: PolkaMarker.yellow
        }
    }

    /// An ink of the pencil, by its name in the project file, in the kit's pen colours (`color.pen`): carmine the red,
    /// forest the green, ochre the orange, graphite and any other name graphite.
    static func pen(_ name: String) -> PolkaRGBA {
        switch name {
        case "carmine": PolkaPen.red
        case "blue": PolkaPen.blue
        case "forest": PolkaPen.green
        case "ochre": PolkaPen.orange
        case "violet": PolkaPen.violet
        default: PolkaPen.graphite
        }
    }

    /// A stroke's shape and its ink.
    struct Outline {
        let path: CGPath
        let colour: CGColor
    }

    static func fill(_ outlines: [Outline], alpha: CGFloat, grain: (origin: CGPoint, tile: CGFloat)?, in context: CGContext) {
        context.saveGState()
        context.setAlpha(alpha)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        // Each outline is filled on its own: two strokes' outlines in one path could cancel where they overlap.
        for outline in outlines {
            context.setFillColor(outline.colour)
            context.addPath(outline.path)
            context.fillPath()
        }
        if let grain, let image = Self.grain {
            // The ink stays where the grain is opaque: the speckles of paper a pencil leaves.
            context.setBlendMode(.destinationIn)
            context.draw(image, in: CGRect(origin: grain.origin, size: CGSize(width: grain.tile, height: grain.tile)), byTiling: true)
        }
        context.endTransparencyLayer()
        context.restoreGState()
    }
}
