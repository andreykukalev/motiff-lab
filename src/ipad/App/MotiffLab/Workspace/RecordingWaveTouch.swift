import Foundation

/// What a finger moved along the recording's wave takes (kit rules, «Запись: отрезок, курсор, скорость», 18.12; canvas
/// R-01 to R-04): an edge's handle, which wins over the cursor; the cursor; inside the segment the cursor too; else it
/// draws a new segment, once it has moved far enough (`draws`). Only the rules, in points along a
/// row; the session acts on what is taken (PolkaRecordingTouch.swift) and the wave's views draw it.
enum RecordingWaveTouch: Equatable, Sendable {
    case edge(RecordingSegment.Edge)
    case cursor
    case draw

    /// What a finger that went down `x` points from a row's left takes: the nearer handle within half a touch target of
    /// it (`handles`, nil where an edge is not in the row), else the cursor within that reach (nil where it is not in
    /// the row), else the cursor when the moment is inside the segment, else a new segment (E-reccursor-3). `over` the
    /// row's bars there is only the cursor's knob, the handles hang under them (E-reccursor-16).
    static func taken(at x: Double, over: Bool = false, handles: (start: Double?, end: Double?), cursor: Double?, inside: Bool) -> RecordingWaveTouch {
        let reach = Double(PolkaSize.touchMin) / 2
        if over, let cursor, abs(cursor - x) <= reach { return .cursor }
        let near = [(RecordingSegment.Edge.start, handles.start), (.end, handles.end)]
            .compactMap { edge, at in at.map { (edge, abs($0 - x)) } }
            .filter { $0.1 <= reach }
            .min { $0.1 < $1.1 }
        if let near { return .edge(near.0) }
        if let cursor, abs(cursor - x) <= reach { return .cursor }
        return inside ? .cursor : .draw
    }

    /// Where the handles of a segment stand in a row, in points from its left: under its edges, and spread apart about
    /// its middle while it is shorter there than `PolkaMeasure.waveShortSegment` (kit rules: «Отрезок короче 90 pt: ручки
    /// расходятся в стороны», E-reccursor-4). Nil where an edge is not in the row.
    static func handles(start: Double?, end: Double?) -> (start: Double?, end: Double?) {
        let least = Double(PolkaMeasure.waveShortSegment)
        guard let start, let end, end - start < least else { return (start, end) }
        let middle = (start + end) / 2
        return (middle - least / 2, middle + least / 2)
    }

    /// Whether what draws has moved far enough from where it went down for a new segment, `moved` points: a finger past a
    /// touch's slip (`touch-slop`, kit rules, «Зоны касания и жесты»: «запись»), the stylus the 10 it always had (E-reccursor-1).
    static func draws(after moved: Double, finger: Bool) -> Bool {
        moved >= Double(finger ? PolkaBehavior.touchSlop : PolkaMeasure.waveDrawThreshold)
    }

    /// The row a place `y` points down the rows' space falls in, by the rows' bars as laid out (`bars`, each row's top
    /// and bottom): the row whose bars are nearest it; nil with none laid out. A finger that draws on into the next row
    /// draws the segment across rows (kit rules: «Отрезок может идти через строки», E-recsaved-8).
    static func row(at y: Double, bars: [Int: ClosedRange<Double>]) -> Int? {
        bars.min { distance(y, $0.value) < distance(y, $1.value) }?.key
    }

    private static func distance(_ y: Double, _ bars: ClosedRange<Double>) -> Double {
        y < bars.lowerBound ? bars.lowerBound - y : y > bars.upperBound ? y - bars.upperBound : 0
    }
}
