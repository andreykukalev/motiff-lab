import Foundation

/// Where the bars of the whole piece small lie in its picture (the page's `wholePicture`, Scripts/score/whole-piece.ts), in the picture's
/// points, and when each sounds: what a stretch of the piece covers, where the sound stands, which bar a touch is on.
struct PolkaWholeBars: Equatable, Sendable {
    /// Where across a bar an onset stands.
    struct Onset: Equatable, Sendable {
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
        let onsets: [Onset]

        var id: Double { tick }

        /// Where `tick` stands in the bar: from the first onset's note to the barline, evenly between two onsets.
        func x(of tick: Double) -> Double {
            let ends = Onset(tick: end, x: frame.maxX)
            guard let next = (onsets + [ends]).first(where: { $0.tick > tick }) else { return ends.x }
            guard let last = onsets.last(where: { $0.tick <= tick }), next.tick > last.tick else { return next.x }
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

    /// The bar touched at `point`: on its staves and noteheads, or `reach` above or below them; nil for the margin.
    func bar(under point: CGPoint, reach: Double) -> Bar? {
        bars.first { bar in
            (bar.frame.minX..<bar.frame.maxX).contains(point.x) && (bar.above - reach...bar.below + reach).contains(point.y)
        }
    }

    /// The height of each line's stretch of a picture `height` high, one under another, so a line can be scrolled to.
    func lines(of height: Double) -> [Double] {
        let tops = Dictionary(grouping: bars, by: \.line).sorted { $0.key < $1.key }.map { $0.value.map(\.above).min() ?? 0 }
        let starts = [0] + tops.dropFirst()
        return zip(starts, starts.dropFirst() + [height]).map { max($1 - $0, 0) }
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
            let onsets = (bar["onsets"] as? [[String: Any]] ?? []).compactMap { onset -> Onset? in
                guard let at = (onset["tick"] as? NSNumber)?.doubleValue, let x = (onset["x"] as? NSNumber)?.doubleValue else { return nil }
                return Onset(tick: at, x: x)
            }
            return Bar(tick: tick, end: end, line: Int(line), frame: CGRect(x: left, y: top, width: right - left, height: bottom - top),
                       above: number("above") ?? top, below: number("below") ?? bottom, onsets: onsets)
        }
        if bars.isEmpty { return nil }
    }
}
