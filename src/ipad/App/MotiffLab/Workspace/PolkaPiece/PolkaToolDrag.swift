import CoreGraphics

/// A card of «Инструменты» on its way by its grip (canvas TL-01): it goes with the finger, and the others make room for it as its
/// edge passes the middle of theirs. Pure: places are points from the top of the first card, the finger's by any one origin.
struct PolkaToolDrag: Equatable {
    let tool: PolkaTool
    /// The cards from top to bottom as they stand now.
    private(set) var order: [PolkaTool]
    /// The top of the card on its way.
    private(set) var top: CGFloat
    private let heights: [PolkaTool: CGFloat]
    private let began: [PolkaTool]
    /// From the finger to the top of the card.
    private let hold: CGFloat

    /// The finger went down on the grip of `tool` at `finger`; nil before every card has its height.
    init?(_ tool: PolkaTool, in order: [PolkaTool], heights: [PolkaTool: CGFloat], finger: CGFloat) {
        guard order.contains(tool), order.allSatisfy({ heights[$0] != nil }) else { return nil }
        self.tool = tool
        self.order = order
        self.heights = heights
        began = order
        top = Self.slot(of: tool, in: order, heights)
        hold = top - finger
    }

    /// The finger is at `finger`.
    mutating func move(to finger: CGFloat) {
        top = finger + hold
        while let at = order.firstIndex(of: tool) {
            if at + 1 < order.count, top + height(tool) > middle(of: order[at + 1]) {
                order.swapAt(at, at + 1)
            } else if at > 0, top < middle(of: order[at - 1]) {
                order.swapAt(at, at - 1)
            } else {
                return
            }
        }
    }

    /// How far a card stands from where it stood as the drag began; the one on its way, with the finger.
    func shift(of card: PolkaTool) -> CGFloat {
        (card == tool ? top : Self.slot(of: card, in: order, heights)) - Self.slot(of: card, in: began, heights)
    }

    /// How far the place that waits for the card on its way is from where it stood.
    var waiting: CGFloat { Self.slot(of: tool, in: order, heights) - Self.slot(of: tool, in: began, heights) }

    private func height(_ card: PolkaTool) -> CGFloat { heights[card] ?? 0 }
    private func middle(of card: PolkaTool) -> CGFloat { Self.slot(of: card, in: order, heights) + height(card) / 2 }

    private static func slot(of card: PolkaTool, in order: [PolkaTool], _ heights: [PolkaTool: CGFloat]) -> CGFloat {
        order.prefix { $0 != card }.reduce(0) { $0 + (heights[$1] ?? 0) + PolkaToolMeasure.gap }
    }
}

/// How the list goes on under a card held at its edge.
enum PolkaGripScroll {
    /// How far in `time` with the finger at `finger` of what is `seen`, `way` from where it came down: only towards the edge it was pulled to.
    static func step(finger: CGFloat, way: CGFloat, seen: ClosedRange<CGFloat>, time: Double) -> CGFloat {
        if way < 0, finger < seen.lowerBound + PolkaSize.toolGrip { return -PolkaToolMeasure.scrollSpeed * time }
        if way > 0, finger > seen.upperBound - PolkaSize.toolGrip { return PolkaToolMeasure.scrollSpeed * time }
        return 0
    }
}

/// Where the list of the cards goes as the panel opens.
enum PolkaToolArrival {
    /// The first card that acts, where none that acts is seen with the list scrolled by `scroll` in its `room`; nil to stay there. `lead`: from
    /// the top of what scrolls to the first card.
    static func card(_ order: [PolkaTool], heights: [PolkaTool: CGFloat], acting: Set<PolkaTool>, lead: CGFloat, scroll: CGFloat, room: CGFloat) -> PolkaTool? {
        var top = lead - scroll
        var first: PolkaTool?
        for tool in order {
            let height = heights[tool] ?? 0
            if acting.contains(tool) {
                if top >= 0, top + min(height, PolkaToolMeasure.seen) <= room { return nil }
                first = first ?? tool
            }
            top += height + PolkaToolMeasure.gap
        }
        return first
    }
}
