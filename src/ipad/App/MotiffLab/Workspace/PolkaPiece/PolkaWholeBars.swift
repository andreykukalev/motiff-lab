import Foundation

/// Where the bars of the whole piece small lie in its picture (the page's `wholePicture`, Scripts/score/whole-piece.ts), in the picture's
/// points, and when each sounds: what a stretch of the piece covers, where the sound stands, which bar a touch is on.
struct PolkaWholeBars: Equatable, Sendable {
    /// Where across a bar a moment of it stands.
    struct Moment: Equatable, Sendable {
        let tick: Double
        let x: Double
    }

    struct Bar: Equatable, Sendable, Identifiable {
        let tick: Double
        let end: Double
        /// Its line, from 0.
        let line: Int
        /// Its staves; its noteheads go up to `above` and down to `below`.
        let frame: CGRect
        let above: Double
        let below: Double
        /// The line its time takes across it, from its start through its notes to its end, as in the notes themselves.
        let times: [Moment]

        var id: Double { tick }

        /// Where `tick` stands in the bar: evenly between two moments of its line.
        func x(of tick: Double) -> Double {
            guard let next = times.first(where: { $0.tick > tick }) else { return times.last?.x ?? frame.maxX }
            guard let last = times.last(where: { $0.tick <= tick }) else { return next.x }
            return last.x + (next.x - last.x) * (tick - last.tick) / (next.tick - last.tick)
        }
    }

    /// What a stretch covers on one line, with what `Bar` says of its bars, and whether it opens and closes there.
    struct Run: Equatable, Sendable {
        var frame: CGRect
        var above: Double
        var below: Double
        var opens: Bool
        var closes: Bool
    }

    /// In the piece's order.
    let bars: [Bar]

    /// The stretch line by line; empty where it touches no bar. A stretch that starts or ends at a barline goes to it.
    func runs(of ticks: Range<Double>) -> [Run] {
        let touched = bars.filter { $0.tick < ticks.upperBound && $0.end > ticks.lowerBound }
        guard let first = touched.first, let last = touched.last else { return [] }
        return Dictionary(grouping: touched, by: \.line).sorted { $0.key < $1.key }.map { _, line in
            let opens = line.first == first, closes = line.last == last
            let left = opens && ticks.lowerBound > first.tick ? first.x(of: ticks.lowerBound) : line[0].frame.minX
            let right = closes && ticks.upperBound < last.end ? last.x(of: ticks.upperBound) : line[line.count - 1].frame.maxX
            let whole = line.dropFirst().reduce(line[0].frame) { $0.union($1.frame) }
            return Run(frame: CGRect(x: left, y: whole.minY, width: max(right - left, 0), height: whole.height),
                       above: line.map(\.above).min() ?? whole.minY, below: line.map(\.below).max() ?? whole.maxY, opens: opens, closes: closes)
        }
    }

    /// The bar that sounds at `tick`; the last one at the piece's end.
    func bar(at tick: Double) -> Bar? {
        bars.first { $0.tick <= tick && tick < $0.end } ?? bars.last.flatMap { tick >= $0.end ? $0 : nil }
    }

    /// The bar touched at `point`: on its staves and noteheads, or `reach` above or below them; nil for the paper, which
    /// a touch off `across` is too.
    func bar(under point: CGPoint, reach: Double, across: ClosedRange<Double>) -> Bar? {
        guard across.contains(point.x) else { return nil }
        return bars.first { bar in
            (bar.frame.minX..<bar.frame.maxX).contains(point.x) && (bar.above - reach...bar.below + reach).contains(point.y)
        }
    }

    /// Under the staves where a stretch that starts (`opens`) or ends at `tick` has its edge.
    func edge(_ tick: Double, opens: Bool) -> CGPoint? {
        guard let bar = opens ? bar(at: tick) : bars.last(where: { $0.tick < tick }) else { return nil }
        return CGPoint(x: bar.x(of: tick), y: bar.frame.maxY + PolkaSpace.xs)
    }

    /// When a note starts anywhere in the piece, and where it ends.
    var moments: [Double] { Set(bars.flatMap { $0.times.map(\.tick) }).sorted() }

    /// The start of the note nearest to `point`, in the bar nearest to it.
    func moment(nearest point: CGPoint) -> Double? {
        func away(_ bar: Bar) -> Double {
            hypot(max(bar.frame.minX - point.x, 0, point.x - bar.frame.maxX), max(bar.above - point.y, 0, point.y - bar.below))
        }
        return bars.min { away($0) < away($1) }?.times.min { abs($0.x - point.x) < abs($1.x - point.x) }?.tick
    }

    /// The staves of each line, in the piece's order, so a line can be scrolled to.
    var lines: [CGRect] {
        Dictionary(grouping: bars, by: \.line).sorted { $0.key < $1.key }.map { _, line in line.dropFirst().reduce(line[0].frame) { $0.union($1.frame) } }
    }
}

extension PolkaWholeBars {
    /// The page's `bars`; nil for anything else.
    init?(answer: Any?) {
        guard let given = answer as? [[String: Any]] else { return nil }
        bars = given.compactMap { bar in
            func number(_ key: String) -> Double? { (bar[key] as? NSNumber)?.doubleValue }
            guard let tick = number("tick"), let end = number("end"), let line = number("system"), let left = number("left"),
                  let right = number("right"), let top = number("top"), let bottom = number("bottom") else { return nil }
            let times = (bar["times"] as? [[String: Any]] ?? []).compactMap { moment -> Moment? in
                guard let at = (moment["tick"] as? NSNumber)?.doubleValue, let x = (moment["x"] as? NSNumber)?.doubleValue else { return nil }
                return Moment(tick: at, x: x)
            }
            return Bar(tick: tick, end: end, line: Int(line), frame: CGRect(x: left, y: top, width: right - left, height: bottom - top),
                       above: number("above") ?? top, below: number("below") ?? bottom, times: times)
        }
        if bars.isEmpty { return nil }
    }

    /// The page's `numbers`.
    static func rects(_ answer: Any?) -> [CGRect] {
        (answer as? [[String: Any]] ?? []).compactMap { rect in
            func number(_ key: String) -> Double? { (rect[key] as? NSNumber)?.doubleValue }
            guard let left = number("left"), let top = number("top"), let right = number("right"), let bottom = number("bottom") else { return nil }
            return CGRect(x: left, y: top, width: right - left, height: bottom - top)
        }
    }
}
