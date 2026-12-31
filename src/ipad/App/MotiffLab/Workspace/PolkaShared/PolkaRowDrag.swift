import CoreGraphics

/// A row of a list on its way by its grip (`PolkaRowGrip`; canvas TL-01, SP-01): it goes with the finger, and the others make room for
/// it as its edge passes the middle of theirs. Pure: places are points from the top of the first row, the finger's by any one origin.
struct PolkaRowDrag<Row: Hashable>: Equatable {
    let row: Row
    /// The rows from top to bottom as they stand now.
    private(set) var order: [Row]
    /// The top of the row on its way.
    private(set) var top: CGFloat
    private let heights: [Row: CGFloat]
    /// Between two rows.
    private let gap: CGFloat
    private let began: [Row]
    /// From the finger to the top of the row.
    private let hold: CGFloat

    /// The finger went down on the grip of `row` at `finger`; nil before every row has its height.
    init?(_ row: Row, in order: [Row], heights: [Row: CGFloat], gap: CGFloat = 0, finger: CGFloat) {
        guard order.contains(row), order.allSatisfy({ heights[$0] != nil }) else { return nil }
        self.row = row
        self.order = order
        self.heights = heights
        self.gap = gap
        began = order
        top = Self.slot(of: row, in: order, heights, gap)
        hold = top - finger
    }

    /// The finger is at `finger`.
    mutating func move(to finger: CGFloat) {
        top = finger + hold
        while let at = order.firstIndex(of: row) {
            if at + 1 < order.count, top + height(row) > middle(of: order[at + 1]) {
                order.swapAt(at, at + 1)
            } else if at > 0, top < middle(of: order[at - 1]) {
                order.swapAt(at, at - 1)
            } else {
                return
            }
        }
    }

    /// How far a row stands from where it stood as the drag began; the one on its way, with the finger.
    func shift(of other: Row) -> CGFloat {
        (other == row ? top : slot(of: other, in: order)) - slot(of: other, in: began)
    }

    /// How far the place that waits for the row on its way is from where it stood.
    var waiting: CGFloat { slot(of: row, in: order) - slot(of: row, in: began) }

    private func height(_ other: Row) -> CGFloat { heights[other] ?? 0 }
    private func middle(of other: Row) -> CGFloat { slot(of: other, in: order) + height(other) / 2 }
    private func slot(of other: Row, in order: [Row]) -> CGFloat { Self.slot(of: other, in: order, heights, gap) }

    private static func slot(of other: Row, in order: [Row], _ heights: [Row: CGFloat], _ gap: CGFloat) -> CGFloat {
        order.prefix { $0 != other }.reduce(0) { $0 + (heights[$1] ?? 0) + gap }
    }
}
