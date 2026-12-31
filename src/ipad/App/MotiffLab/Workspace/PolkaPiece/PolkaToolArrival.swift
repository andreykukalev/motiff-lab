import CoreGraphics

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
