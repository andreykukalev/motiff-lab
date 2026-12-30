import CoreGraphics
import Foundation

/// Where the two arcs of the stylus' palette stand round its tip (kit rules, «Стилус без панелей»; canvas ST-05, ST-14, ST-21): each
/// button at the kit's step from the next, the middle of both on the side without the barrel. Angles are in degrees on the screen,
/// from its right clockwise. Pure: sizes and points only.
struct PaletteArc: Equatable {
    /// One of the two arcs by the kit's measures.
    struct Ring: Equatable {
        let radius: CGFloat
        let band: CGFloat
        let button: CGFloat
        let step: CGFloat

        static let outer = Ring(radius: PolkaStylusMeasure.paletteOuter, band: PolkaStylusMeasure.paletteOuterBand,
                                button: PolkaStylusMeasure.paletteOuterButton, step: PolkaStylusMeasure.paletteOuterStep)
        static let inner = Ring(radius: PolkaStylusMeasure.paletteInner, band: PolkaStylusMeasure.paletteInnerBand,
                                button: PolkaSize.touchMin, step: PolkaStylusMeasure.paletteInnerStep)
    }

    /// The most buttons either arc has: the room they need is found once, so another tool's colours move nothing.
    struct Most: Equatable {
        let outer: Int
        let inner: Int
    }

    /// The tip, or where the palette was moved from it to fit.
    let centre: CGPoint
    /// The middle of both arcs.
    let middle: CGFloat

    /// The palette at `tip` with its barrel at `barrel`, whole within a sheet of `size`: the least turned that fits, up to the kit's
    /// turn, else the one that then moves the least. Without a barrel it is up to the left of the tip, for a left hand to the right.
    init(tip: CGPoint, barrel: CGFloat?, leftHand: Bool, in size: CGSize, most: Most) {
        let wanted = barrel.map { $0 + 180 } ?? (leftHand ? -45 : -135)
        let sheet = CGRect(origin: .zero, size: size)
        let turns = (0...PolkaStylusMeasure.paletteTurn).flatMap { [CGFloat($0), CGFloat(-$0)] }
        let stands = turns.map { turn -> (middle: CGFloat, shift: CGVector) in
            let middle = wanted + turn
            return (middle, Self.shift(Self.bounds(around: middle, most: most).offsetBy(dx: tip.x, dy: tip.y), into: sheet))
        }
        // The first of the shortest: `turns` begins with the least turned.
        let best = stands.dropFirst().reduce(stands[0]) { $1.shift.length < $0.shift.length - Self.hair ? $1 : $0 }
        middle = best.middle
        centre = CGPoint(x: tip.x + best.shift.dx, y: tip.y + best.shift.dy)
    }

    /// The middle of a button of a ring that has `count`.
    func spot(_ index: Int, of count: Int, on ring: Ring) -> CGPoint {
        let at = Self.point(angle(index, of: count, on: ring), ring.radius)
        return CGPoint(x: centre.x + at.x, y: centre.y + at.y)
    }

    /// The angles of the first and the last button of a ring that has `count`, between which its band is drawn.
    func ends(of count: Int, on ring: Ring) -> (first: CGFloat, last: CGFloat) {
        (angle(0, of: count, on: ring), angle(count - 1, of: count, on: ring))
    }

    /// Less than this is no difference of a length.
    private static let hair: CGFloat = 0.01

    private func angle(_ index: Int, of count: Int, on ring: Ring) -> CGFloat {
        Self.angle(index, of: count, on: ring, around: middle)
    }

    private static func angle(_ index: Int, of count: Int, on ring: Ring, around middle: CGFloat) -> CGFloat {
        middle + (CGFloat(index) - CGFloat(count - 1) / 2) * ring.step
    }

    private static func point(_ angle: CGFloat, _ radius: CGFloat) -> CGPoint {
        CGPoint(x: radius * cos(angle * .pi / 180), y: radius * sin(angle * .pi / 180))
    }

    /// What both bands cover round a tip at zero, with the line round them.
    private static func bounds(around middle: CGFloat, most: Most) -> CGRect {
        bounds(.outer, most.outer, around: middle).union(bounds(.inner, most.inner, around: middle))
    }

    private static func bounds(_ ring: Ring, _ count: Int, around middle: CGFloat) -> CGRect {
        let first = angle(0, of: count, on: ring, around: middle), last = angle(count - 1, of: count, on: ring, around: middle)
        // The arc is widest at its ends and where it crosses an axis.
        let axes = stride(from: (first / 90).rounded(.up) * 90, through: last, by: 90)
        let reach = ring.band / 2 + PolkaSize.lineWidth
        return ([first, last] + axes).reduce(CGRect.null) { covered, angle in
            covered.union(CGRect(origin: point(angle, ring.radius), size: .zero).insetBy(dx: -reach, dy: -reach))
        }
    }

    /// The shortest way for `box` to lie in `sheet`; to its top left where it is larger.
    private static func shift(_ box: CGRect, into sheet: CGRect) -> CGVector {
        func along(_ low: CGFloat, _ high: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
            low < from || high - low > to - from ? from - low : min(to - high, 0)
        }
        return CGVector(dx: along(box.minX, box.maxX, sheet.minX, sheet.maxX), dy: along(box.minY, box.maxY, sheet.minY, sheet.maxY))
    }
}

private extension CGVector {
    var length: CGFloat { hypot(dx, dy) }
}
