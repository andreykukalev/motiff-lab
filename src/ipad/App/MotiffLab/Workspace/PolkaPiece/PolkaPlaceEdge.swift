import Foundation

/// Where an edge of the chosen place goes by whole bars, the buttons' way for the handles (E-edge-4).
enum PolkaPlaceEdge {
    /// The `place` with its start at the start of the bar `by` from the one it starts in, or its end at the end of the one
    /// `by` from the one it ends in; in the piece's first (last) bar, out to that bar's own start (end), as «+1 после места»
    /// goes. nil where the edge has nowhere to go.
    static func moved(_ place: ScoreSelection, start: Bool, by: Int, beats: BarBeats) -> Range<Double>? {
        let own = start ? place.firstBar : place.lastBar
        let outermost = start ? by < 0 && own == beats.bars.first?.number : by > 0 && own == beats.bars.last?.number
        let bar = outermost ? own : own + by
        guard start ? bar <= place.lastBar : bar >= place.firstBar, let whole = beats.span(bars: bar...bar) else { return nil }
        let moved = start ? whole.lowerBound..<place.end : place.onset..<whole.upperBound
        return moved == place.onset..<place.end ? nil : moved
    }
}
