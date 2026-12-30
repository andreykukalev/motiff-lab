import CoreGraphics
import Foundation

/// A point the pen passed through, with its pressure from 0 to 1: 0.5 for a finger, which has none.
struct InkSample: Equatable, Sendable {
    var point: CGPoint
    var pressure: Double

    init(_ point: CGPoint, pressure: Double = 0.5) {
        self.point = point
        self.pressure = pressure
    }

    /// The pressure a touch's force gives, as the strokes have always been kept: an ordinary press of the Pencil (force
    /// about 1) is 0.5, a finger (no force) 0.5 too.
    static func pressure(force: CGFloat, pencil: Bool) -> Double {
        pencil && force > 0 ? min(1, max(0, Double(force) / 2)) : 0.5
    }

    /// The points before the first one outside `area`: a stroke stops where it leaves the sheet (ST-01).
    static func within(_ area: CGRect, _ samples: [InkSample]) -> [InkSample] {
        Array(samples.prefix { area.contains($0.point) })
    }

    /// Whether the stylus stayed within `reach` of where it came down: it made a dot, not a line (ST-01).
    static func isDot(_ samples: [InkSample], within reach: CGFloat) -> Bool {
        guard let from = samples.first?.point else { return false }
        return samples.allSatisfy { hypot($0.point.x - from.x, $0.point.y - from.y) <= reach }
    }
}

/// The outline of a stroke, filled (#479 item 7): exactly the shape the score page draws for a kept mark
/// (Scripts/score/pencil-marks.ts `outlinePath`), so the stroke being written and the stroke kept are one shape and the
/// line no longer thins when the Pencil lifts. Each point's half-thickness follows its pressure for the pencil, eased
/// with its neighbours'; the line's two edges are eased with quadratic curves through their midpoints and joined by
/// round ends.
enum InkOutline {
    /// The segments each round end is drawn with.
    static let capSegments = 12

    /// A point's half-thickness: pressure 0.5 draws the stroke's own size, a light touch thinner, a firm one thicker.
    static func radius(_ radius: Double, pressure: Double, followsPressure: Bool) -> Double {
        followsPressure ? radius * (0.5 + min(1, max(0, pressure))) : radius
    }

    /// Each point's half-thickness, eased with its neighbours' so a pressure change does not show as a step.
    static func radii(_ samples: [InkSample], radius: Double, followsPressure: Bool) -> [Double] {
        let raw = samples.map { Self.radius(radius, pressure: $0.pressure, followsPressure: followsPressure) }
        return raw.indices.map { index in
            (raw[max(0, index - 1)] + 2 * raw[index] + raw[min(raw.count - 1, index + 1)]) / 4
        }
    }

    /// The stroke's outline as a path to fill; empty without points, a dot for one point.
    static func path(_ samples: [InkSample], radius: Double, followsPressure: Bool) -> CGPath {
        let path = CGMutablePath()
        guard let first = samples.first else { return path }
        let radii = radii(samples, radius: radius, followsPressure: followsPressure)
        if samples.allSatisfy({ $0.point == first.point }) {
            let r = CGFloat(radii[0])
            path.addEllipse(in: CGRect(x: first.point.x - r, y: first.point.y - r, width: 2 * r, height: 2 * r))
            return path
        }
        let (left, right, directions) = edges(samples, radii: radii)
        path.move(to: left[0])
        smooth(left, into: path)
        cap(path, at: samples[samples.count - 1].point, radius: radii[radii.count - 1], from: directions[directions.count - 1] + .pi / 2)
        smooth(Array(right.reversed()), into: path)
        cap(path, at: first.point, radius: radii[0], from: directions[0] - .pi / 2)
        path.closeSubpath()
        return path
    }

    /// The two edges, each point's half-thickness from the centre line across the way it runs there, and that way.
    private static func edges(_ samples: [InkSample], radii: [Double]) -> (left: [CGPoint], right: [CGPoint], directions: [Double]) {
        var left: [CGPoint] = []
        var right: [CGPoint] = []
        var directions: [Double] = []
        for index in samples.indices {
            let before = samples[max(0, index - 1)].point
            let after = samples[min(samples.count - 1, index + 1)].point
            var dx = Double(after.x - before.x)
            var dy = Double(after.y - before.y)
            let length = hypot(dx, dy)
            if length == 0 {
                dx = 1
                dy = 0
            } else {
                dx /= length
                dy /= length
            }
            let r = radii[index]
            let point = samples[index].point
            left.append(CGPoint(x: Double(point.x) - dy * r, y: Double(point.y) + dx * r))
            right.append(CGPoint(x: Double(point.x) + dy * r, y: Double(point.y) - dx * r))
            directions.append(atan2(dy, dx))
        }
        return (left, right, directions)
    }

    /// A line through the points after the first, eased with quadratic curves through their midpoints, as the page's.
    private static func smooth(_ points: [CGPoint], into path: CGMutablePath) {
        guard points.count > 1 else { return }
        for index in 1..<(points.count - 1) {
            let mid = CGPoint(x: (points[index].x + points[index + 1].x) / 2, y: (points[index].y + points[index + 1].y) / 2)
            path.addQuadCurve(to: mid, control: points[index])
        }
        path.addLine(to: points[points.count - 1])
    }

    /// A round end: half a circle about the end point, from the edge at angle `start` round the outside of the stroke.
    private static func cap(_ path: CGMutablePath, at centre: CGPoint, radius: Double, from start: Double) {
        for step in 1...capSegments {
            let angle = start - Double.pi * Double(step) / Double(capSegments)
            path.addLine(to: CGPoint(x: Double(centre.x) + radius * cos(angle), y: Double(centre.y) + radius * sin(angle)))
        }
    }
}

/// What is left of a stroke after the eraser passed along a path (#479 item 7): the runs of its centre line farther from
/// the path than the eraser's reach and the stroke's own half-thickness, as a real eraser leaves a line in pieces. For
/// a PDF's pages; on the notes the score page cuts by the same rule (`eraseAlong`, Scripts/score/eraser.ts).
enum InkSplit {
    /// The pieces left, each keeping the stroke's own points and ending at the ring's very edge; nil when the eraser missed the
    /// stroke, empty when it took all of it. A crumb shorter than half the line's thickness goes too.
    static func pieces(_ samples: [InkSample], radius: Double, path: [CGPoint], reach: Double) -> [[InkSample]]? {
        guard let first = samples.first, !path.isEmpty else { return nil }
        let limit = reach + radius
        guard near(bounds(samples.map(\.point)), bounds(path), within: limit) else { return nil }
        let under = { (sample: InkSample) in distance(from: sample.point, to: path) <= limit }
        var gone = under(first)
        var met = gone
        var runs: [[InkSample]] = gone ? [] : [[first]]
        for (from, to) in zip(samples, samples.dropFirst()) {
            for edge in edges(from, to, step: max(minStep, limit / 4), under: under) {
                if gone { runs.append([edge]) } else { runs[runs.count - 1].append(edge) }
                gone.toggle()
                met = true
            }
            if !gone { runs[runs.count - 1].append(to) }
        }
        return met ? runs.filter { $0.count > 1 && length($0) > radius } : nil
    }

    /// The shortest step a line is looked along in, and the halvings that then find the ring's edge.
    private static let minStep = 0.5
    private static let halvings = 10

    /// Where the line between two points goes under the eraser and comes out again, in order, each its last place outside. It is
    /// looked at in steps shorter than the eraser is wide, so none is missed.
    private static func edges(_ from: InkSample, _ to: InkSample, step: Double, under: (InkSample) -> Bool) -> [InkSample] {
        let parts = max(1, (length([from, to]) / step).rounded(.up))
        var found: [InkSample] = []
        var was = under(from)
        for part in stride(from: 1, through: parts, by: 1) {
            let now = under(between(from, to, part / parts))
            guard now != was else { continue }
            var (out, inside) = now ? (part - 1, part) : (part, part - 1)
            for _ in 0..<halvings {
                let middle = (out + inside) / 2
                if under(between(from, to, middle / parts)) { inside = middle } else { out = middle }
            }
            found.append(between(from, to, out / parts))
            was = now
        }
        return found
    }

    /// The point `share` of the way between two, its pressure too.
    private static func between(_ from: InkSample, _ to: InkSample, _ share: Double) -> InkSample {
        InkSample(CGPoint(x: from.point.x + share * (to.point.x - from.point.x), y: from.point.y + share * (to.point.y - from.point.y)),
                  pressure: from.pressure + share * (to.pressure - from.pressure))
    }

    private static func length(_ run: [InkSample]) -> Double {
        zip(run, run.dropFirst()).reduce(0) { $0 + hypot(Double($1.1.point.x - $1.0.point.x), Double($1.1.point.y - $1.0.point.y)) }
    }

    /// The box round the points (a point's box has no size): a quick no before every point is measured.
    static func bounds(_ points: [CGPoint]) -> CGRect {
        guard let first = points.first else { return .null }
        var box = CGRect(origin: first, size: .zero)
        for point in points.dropFirst() {
            box = box.union(CGRect(origin: point, size: .zero))
        }
        return box
    }

    /// Whether two boxes come within `gap` of each other.
    static func near(_ a: CGRect, _ b: CGRect, within gap: Double) -> Bool {
        let reach = CGFloat(gap)
        return a.minX - reach <= b.maxX && b.minX - reach <= a.maxX && a.minY - reach <= b.maxY && b.minY - reach <= a.maxY
    }

    /// How far a point is from a line through the points, or from the one point.
    static func distance(from point: CGPoint, to path: [CGPoint]) -> Double {
        guard path.count > 1 else {
            return path.first.map { hypot(Double($0.x - point.x), Double($0.y - point.y)) } ?? .infinity
        }
        var nearest = Double.infinity
        for index in 1..<path.count {
            nearest = min(nearest, segmentDistance(point, path[index - 1], path[index]))
        }
        return nearest
    }

    private static func segmentDistance(_ point: CGPoint, _ a: CGPoint, _ b: CGPoint) -> Double {
        let dx = Double(b.x - a.x)
        let dy = Double(b.y - a.y)
        let lengthSquared = dx * dx + dy * dy
        let t = lengthSquared == 0 ? 0 : max(0, min(1, (Double(point.x - a.x) * dx + Double(point.y - a.y) * dy) / lengthSquared))
        return hypot(Double(a.x) + t * dx - Double(point.x), Double(a.y) + t * dy - Double(point.y))
    }
}
