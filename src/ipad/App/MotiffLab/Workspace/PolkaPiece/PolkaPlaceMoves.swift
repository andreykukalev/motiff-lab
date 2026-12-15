import Foundation

/// The place's moves on the shelf of «Полка» that the kept rules do not make (canvas B-62, B-64; brief 4.3.12): pure rules
/// over bar numbers. Stage 1 has no phrases of the musician's own (phrases are only the musician's, never found ones), so
/// the neighbours are the stretches of the place's own length: on, «Следующая фраза» and «+ дальше» are `SelectionNext`'s
/// next bars and with bars; back, «Предыдущая фраза» is `previous` here. «±1 такт» plays the place with `around`'s bars.
enum PolkaPlaceMoves {
    /// The stretch of the place's length that ends the bar before it, from the piece's `firstBar` on; nil at the start.
    static func previous(first: Int, last: Int, firstBar: Int) -> ClosedRange<Int>? {
        guard first > firstBar else { return nil }
        let length = max(1, last - first + 1)
        return max(first - length, firstBar)...(first - 1)
    }

    /// The place's bars with one bar before and one after, within the piece's `bars`.
    static func around(first: Int, last: Int, bars: ClosedRange<Int>) -> ClosedRange<Int> {
        max(first - 1, bars.lowerBound)...min(last + 1, bars.upperBound)
    }
}
