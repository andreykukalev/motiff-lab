import SwiftUI

/// The shelf of a piece screen (kit rules, «Лист на пюпитре», «Весь холст в виде «Лист на пюпитре»», 21.12, and «Семь
/// правок», 23.12; canvas PS-01, PS-02, PS-08, R-01, P-01): light (`color.shelf`, the paper «ночью» in the dark theme)
/// under a hairline, always at the bottom, with no words under its icons. The place's group on the left (`leading`), what
/// is on beside the set (`held`: the notes' two slots, as wide empty as full), the set, which is the same in every state
/// (`centre`, each view one group of it, never broken; brief 6.8.4 item 13), and the screen's own on the right
/// (`trailing`). Where they stand is PolkaShelfLayout's: `middle` says what the shelf's middle is the middle of, and
/// `reserve` is the most the left group needs in any state, so the rows are the same whatever is chosen.
struct PolkaShelfRows<Leading: View, Held: View, Centre: View, Trailing: View>: View {
    let middle: PolkaShelfLayout.Middle
    let reserve: CGFloat
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let held: () -> Held
    @ViewBuilder let centre: () -> Centre
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        PolkaShelfLayout(middle: middle, reserve: reserve) {
            HStack(spacing: 0) { leading() }
            HStack(spacing: 0) { held() }
            HStack(spacing: 0) { trailing() }
            centre()
        }
        .frame(maxWidth: .infinity)
        .background(PolkaColor.shelf.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { PolkaRule(colour: PolkaColor.hair).accessibilityHidden(true) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-shelf")
    }
}

/// Where the shelf's groups stand (PolkaShelfRows): the first view is the left group, the second what is held beside
/// the set, the third the right group, the rest the set's groups in order. One row of `size.shelf` while everything fits
/// on both sides of the shelf's middle, which is the middle of the whole set (a recording) or of its first group (the
/// notes: Play, exactly in the middle in every state; kit of 23.12). Else two rows, `size.shelf-portrait` high (portrait,
/// half the screen, the 8-inch iPad, a large text; canvas P-01…P-07, PS-08): over the set the left group, what is held
/// and the right group; under them the set in the middle as one group, as P-01 and PS-08 draw it, so Play stands still
/// there too. No target is made smaller and nothing goes into «Ещё»: where the set does not fit its row, a group that
/// has a lesser form takes it (the speed as its number alone, canvas R-07); narrower still its groups go on to further
/// rows whole, and the right groups under the left one.
struct PolkaShelfLayout: Layout {
    /// What stands in the middle of the shelf in one row.
    enum Middle {
        case set
        case firstGroup
    }

    /// The views before the set's, in their order.
    private enum Side: Int, CaseIterable {
        case leading, held, trailing
    }

    /// Between two groups; between rows and round them (kit: 152 is 64 and 76 with three of these).
    static let gap = PolkaSpace.sm
    static let rowGap = PolkaSpace.xs
    /// The least and the most from the screen's sides.
    static let edge = PolkaSpace.xs...PolkaSpace.lg

    let middle: Middle
    var reserve: CGFloat = 0

    /// The groups' sizes: `reserve` the least room the left group needs in any state, `leading` its size with all the
    /// room, `narrow` the set's groups at their least widths.
    struct Sizes {
        var reserve: CGFloat
        var leading = CGSize.zero
        var held = CGSize.zero
        var trailing = CGSize.zero
        var centre: [CGSize]
        var narrow: [CGSize]
    }

    /// The shelf's size and each view's frame in it, in the order of the views.
    struct Plan: Equatable {
        var size: CGSize
        var leading: CGRect
        var held: CGRect
        var trailing: CGRect
        var centre: [CGRect]

        var frames: [CGRect] { [leading, held, trailing] + centre }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        plan(width: proposal.width, subviews: subviews)?.size ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let plan = plan(width: bounds.width, subviews: subviews) else { return }
        for (subview, frame) in zip(subviews, plan.frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                          proposal: ProposedViewSize(frame.size))
        }
    }

    private func plan(width: CGFloat?, subviews: Subviews) -> Plan? {
        let sides = Side.allCases.count
        guard subviews.count > sides else { return nil }
        let narrowest = ProposedViewSize(width: 0, height: nil)
        let centre = subviews.dropFirst(sides)
        func whole(_ side: Side) -> CGSize { subviews[side.rawValue].sizeThatFits(.unspecified) }
        let sizes = Sizes(reserve: max(reserve, subviews[Side.leading.rawValue].sizeThatFits(narrowest).width),
                          leading: whole(.leading), held: whole(.held), trailing: whole(.trailing), centre: centre.map { $0.sizeThatFits(.unspecified) },
                          narrow: centre.map { $0.sizeThatFits(narrowest) })
        return Self.plan(width: width, middle: middle, sizes: sizes)
    }

    /// The plan for a shelf `width` wide, or as wide as one row needs (nil).
    static func plan(width: CGFloat?, middle: Middle, sizes: Sizes) -> Plan {
        // What must stand on each side of the shelf's middle.
        let before = middle == .set ? span(of: sizes.centre) / 2 : (sizes.centre.first?.width ?? 0) / 2
        let left = before + beside(sizes.held) + gap + sizes.reserve
        let right = span(of: sizes.centre) - before + beside(sizes.trailing)
        let needed = 2 * (max(left, right) + edge.lowerBound)
        let width = width.flatMap { $0.isFinite ? $0 : nil } ?? needed
        guard needed <= width else { return folded(width: width, sizes: sizes) }
        let height = max(([sizes.leading, sizes.held, sizes.trailing] + sizes.centre).map(\.height).max() ?? 0, PolkaSize.shelf)
        let set = width / 2 - before
        let start = margin(width / 2 - left)
        let held = set - beside(sizes.held)
        return Plan(size: CGSize(width: width, height: height),
                    leading: frame(sizes.leading, at: start, upTo: held - gap, top: 0, height: height),
                    held: frame(sizes.held, at: held, top: 0, height: height),
                    trailing: frame(sizes.trailing, at: width - margin(width / 2 - right) - sizes.trailing.width, top: 0, height: height),
                    centre: row(sizes.centre, from: set, top: 0, height: height))
    }

    /// The sides over the set: the left group, what is held and the right group in a row (the two last under the left
    /// one where they do not fit beside it), then the set's rows.
    private static func folded(width: CGFloat, sizes: Sizes) -> Plan {
        let right = beside(sizes.held) + sizes.trailing.width
        let together = sizes.reserve + gap + right + 2 * edge.lowerBound <= width
        let side = margin((width - (together ? sizes.reserve + gap + right : max(sizes.reserve, right))) / 2)
        let trailing = width - side - sizes.trailing.width
        let held = trailing - beside(sizes.held)
        let height = max(sizes.leading.height, PolkaSize.reach)
        let leading = frame(sizes.leading, at: side, upTo: (together ? held : width - side + gap) - gap, top: rowGap, height: height)
        var top = rowGap + height + rowGap
        let rightTop = together ? rowGap : top
        let rightHeight = max(sizes.held.height, sizes.trailing.height, PolkaSize.reach)
        if !together { top += rightHeight + rowGap }
        var centre: [CGRect] = []
        let room = width - 2 * edge.lowerBound
        let whole = span(of: sizes.centre) <= room || span(of: sizes.narrow) > room
        for groups in rows(whole ? sizes.centre : sizes.narrow, in: room) {
            let height = max(groups.map(\.height).max() ?? 0, PolkaSize.reach)
            centre += row(groups, from: max((width - span(of: groups)) / 2, 0), top: top, height: height)
            top += height + rowGap
        }
        return Plan(size: CGSize(width: width, height: top), leading: leading,
                    held: frame(sizes.held, at: held, top: rightTop, height: rightHeight),
                    trailing: frame(sizes.trailing, at: trailing, top: rightTop, height: rightHeight), centre: centre)
    }

    /// The set's groups in rows, as many to a row as fit `room`.
    private static func rows(_ groups: [CGSize], in room: CGFloat) -> [[CGSize]] {
        groups.reduce(into: []) { rows, group in
            if let last = rows.last, span(of: last + [group]) <= room {
                rows[rows.count - 1].append(group)
            } else {
                rows.append([group])
            }
        }
    }

    /// How wide `groups` are side by side.
    private static func span(of groups: [CGSize]) -> CGFloat {
        groups.reduce(0) { $0 + $1.width } + gap * CGFloat(max(groups.count - 1, 0))
    }

    /// The room a side group takes beside its neighbour, its gap with it; none for an empty one.
    private static func beside(_ group: CGSize) -> CGFloat {
        group.width == 0 ? 0 : group.width + gap
    }

    /// How far a side group stands from its side of the screen, of the `spare` room there.
    private static func margin(_ spare: CGFloat) -> CGFloat {
        min(max(spare, edge.lowerBound), edge.upperBound)
    }

    /// `group` from `x`, no further than `end`, in the middle of the row's `height`.
    private static func frame(_ group: CGSize, at x: CGFloat, upTo end: CGFloat = .infinity, top: CGFloat, height: CGFloat) -> CGRect {
        CGRect(x: x, y: top + (height - group.height) / 2, width: min(group.width, max(end - x, 0)), height: group.height)
    }

    /// `groups` side by side from `x`, each in the middle of the row's `height`.
    private static func row(_ groups: [CGSize], from x: CGFloat, top: CGFloat, height: CGFloat) -> [CGRect] {
        var x = x
        return groups.map { group in
            defer { x += group.width + gap }
            return frame(group, at: x, top: top, height: height)
        }
    }
}
