import SwiftUI

/// The parts of the list under a piece's title (PolkaStackList), one under another over its whole width: each as high as it is, the
/// stack's card and the other pieces as `PolkaStackRoom` shares what is left of `height` (nil: as much as they need), evenly while the other pieces are what a search found (`searches`). One pass says
/// them all, so the popover round the list learns its height at once and cuts nothing off.
struct PolkaStackParts: Layout {
    let height: CGFloat?
    var searches = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        return CGSize(width: width, height: heights(of: subviews, width: width).reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var top = bounds.minY
        for (part, height) in zip(subviews, heights(of: subviews, width: bounds.width)) {
            part.place(at: CGPoint(x: bounds.minX, y: top), proposal: ProposedViewSize(width: bounds.width, height: height))
            top += height
        }
    }

    private func heights(of subviews: Subviews, width: CGFloat) -> [CGFloat] {
        let parts = subviews.map { (part: $0[PolkaStackPart.self], whole: $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height) }
        func whole(_ part: PolkaStackPart.Part) -> CGFloat { parts.filter { $0.part == part }.reduce(0) { $0 + $1.whole } }
        let room = PolkaStackRoom(fixed: whole(.fixed), rows: whole(.stack), others: whole(.others), searches: searches)
        return parts.map { part, whole in
            switch part {
            case .fixed: whole
            case .stack: room.card(in: height)
            case .others: room.list(in: height)
            }
        }
    }
}

/// What a part of the list is: it stays whole, or scrolls in the room it gets.
struct PolkaStackPart: LayoutValueKey {
    enum Part { case fixed, stack, others }

    static let defaultValue = Part.fixed
}

/// How the list shares the room it has: the stack's card as high as its rows, as the canvas has it at most, and no higher than leaves a row
/// of the other pieces in view, or half of the room for what a search found; they take the rest.
struct PolkaStackRoom: Equatable {
    /// «Стопка» and its buttons, the search and the name of the list under it.
    var fixed: CGFloat
    /// The stack's rows and the other pieces', whole; none where there are none.
    var rows: CGFloat = 0
    var others: CGFloat = 0
    /// The other pieces are what a search found.
    var searches = false

    func card(in height: CGFloat?) -> CGFloat {
        let room = (height ?? .infinity) - fixed
        let kept = searches ? max(room / 2, PolkaStackMeasure.row) : PolkaStackMeasure.row
        return min(rows, PolkaStackMeasure.card, max(room - min(others, kept), PolkaStackMeasure.row))
    }

    func list(in height: CGFloat?) -> CGFloat {
        min(others, max((height ?? .infinity) - fixed - card(in: height), PolkaStackMeasure.row))
    }
}
