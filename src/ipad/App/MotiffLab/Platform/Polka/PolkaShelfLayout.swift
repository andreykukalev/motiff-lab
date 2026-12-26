import SwiftUI

/// The shelf of a piece screen (kit rules, «Полка „Место в центре“», 23.12; canvas PS-01…PS-08, P-01, R-01…R-07): light
/// (`color.shelf`, the paper «ночью» in the dark theme) under a hairline, always at the bottom, with no words under its
/// icons; the same groups on the notes and on a recording. On the left the sound, the repeat and the hands or the
/// segment's edges (`left`); in the middle the place between its arrows (`middle`), and at its left one place for what is
/// shown now and then (`slot`, as wide empty as full, and wider only into the room left free beside it; none on a recording); then the metronome and the tempo (`right`),
/// and at the side the screen's own (`edge`). Where they stand is PolkaShelfLayout's.
struct PolkaShelfRows<Left: View, Slot: View, Middle: View, Right: View, Edge: View>: View {
    /// The empty place of the metronome before the tempo, on a recording (PolkaShelfLayout.hole).
    var hole: CGFloat = 0
    @ViewBuilder let left: () -> Left
    @ViewBuilder let slot: () -> Slot
    @ViewBuilder let middle: () -> Middle
    @ViewBuilder let right: () -> Right
    @ViewBuilder let edge: () -> Edge

    var body: some View {
        PolkaShelfLayout(hole: hole) {
            HStack(spacing: PolkaMeasure.shelfGap) { left() }
            HStack(spacing: 0) { slot() }
            middle()
            HStack(spacing: 0) { right() }
            HStack(spacing: 0) { edge() }
        }
        .polkaCatches()
        .frame(maxWidth: .infinity)
        .background(PolkaColor.shelf.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { PolkaRule(colour: PolkaColor.hair).accessibilityHidden(true) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-shelf")
    }
}

/// How much wider the shelf's middle is than its usual form (`size.shelf-place-long` less `size.shelf-place`), for
/// PolkaShelfLayout, which gives it that only where there is the room; 0 where the piece has no long name.
struct PolkaShelfLongerKey: LayoutValueKey {
    static let defaultValue: CGFloat = 0
}

/// Where the shelf's groups stand (PolkaShelfRows gives them in the order of `Group`). It works by the groups' measured
/// sizes, so a large text folds it as a narrow window does, and by nothing that is chosen, so nothing moves with it:
/// - one row of `size.shelf`: the middle exactly in the middle of the screen, the slot beside its first arrow, the left
///   group at the left side, the tempo beside the last arrow, the edge at the right side; with nothing at the left and
///   at the side (a PDF's, PS-09, PS-16) also where the tempo leaves the middle no room there: it then stands as near as
///   it can, in its least width where it needs that (PD-09);
/// - two rows (`size.shelf-portrait`: portrait, half the screen, the 10.2- and 9.7-inch iPads): over the slot, the middle
///   and the edge; under them the left group and the tempo at the two sides (P-01, PS-08);
/// - three rows (a third of the screen): the middle; the left group with the slot; the tempo and the edge. The tempo
///   takes its lesser form, the number alone, only here and only where it does not fit; narrower still the slot goes to
///   the last row, and what fits beside nothing has a row of its own.
/// The middle takes its longer form only where that leaves the kit's `sm` clear round it, and never in a narrow window
/// (`shelf-long-least`). No target is made smaller and nothing goes into «Ещё».
struct PolkaShelfLayout: Layout {
    enum Group: Int, CaseIterable {
        case left, slot, middle, right, edge
    }

    /// The groups' sizes: `middle` and `right` in the width offered them, or with all the room (nil), 0 for the least.
    struct Sizes {
        var left: CGSize
        var slot = CGSize.zero
        /// How wide the slot would be with all the room: it takes of it what is free beside it in its row.
        var slotMost: CGFloat = 0
        var middle: (CGFloat?) -> CGSize
        /// How much of the middle's width with all the room is its longer form.
        var longer: CGFloat = 0
        var right: (CGFloat?) -> CGSize
        var edge: CGSize
    }

    /// The shelf's size and each group's frame in it.
    struct Plan: Equatable {
        var size: CGSize
        var frames: [Group: CGRect]

        subscript(_ group: Group) -> CGRect { frames[group] ?? .zero }
    }

    /// The least between two groups and from the sides; between the rows and round them (152 is two rows of 64 and three
    /// of these).
    static let gap = PolkaSpace.xs
    static let rowGap = PolkaSpace.sm

    /// An empty place kept before the tempo in one row, where the notes have the metronome, so that nothing moves between
    /// a piece's notes and its recording; given up where it does not fit (Andrei, 23.12).
    var hole: CGFloat = 0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        plan(width: proposal.width, subviews: subviews)?.size ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let plan = plan(width: bounds.width, subviews: subviews) else { return }
        for group in Group.allCases {
            let frame = plan[group]
            subviews[group.rawValue].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                                           proposal: ProposedViewSize(frame.size))
        }
    }

    private func plan(width: CGFloat?, subviews: Subviews) -> Plan? {
        guard subviews.count == Group.allCases.count else { return nil }
        func size(_ group: Group, _ width: CGFloat?) -> CGSize {
            subviews[group.rawValue].sizeThatFits(ProposedViewSize(width: width, height: nil))
        }
        let sizes = Sizes(left: size(.left, nil), slot: size(.slot, nil), slotMost: size(.slot, .infinity).width, middle: { size(.middle, $0) },
                          longer: subviews[Group.middle.rawValue][PolkaShelfLongerKey.self], right: { size(.right, $0) },
                          edge: size(.edge, nil))
        return Self.plan(width: width, sizes: sizes, hole: hole)
    }

    /// The plan for a shelf `width` wide, or as wide as one row needs (nil).
    static func plan(width: CGFloat?, sizes: Sizes, hole: CGFloat = 0) -> Plan {
        let whole = sizes.middle(nil)
        let usual = sizes.longer > 0 ? sizes.middle(whole.width - sizes.longer) : whole
        let width = width.flatMap { $0.isFinite ? $0 : nil } ?? oneRow(middle: usual, clear: gap, sizes: sizes)
        func rows(_ needed: (CGSize, CGFloat) -> CGFloat) -> CGSize? {
            if sizes.longer > 0, width >= PolkaMeasure.shelfLongLeast, needed(whole, PolkaSpace.sm) <= width { return whole }
            return needed(usual, gap) <= width ? usual : nil
        }
        if let middle = rows({ oneRow(middle: $0, clear: $1, sizes: sizes) }) {
            return inOneRow(width: width, middle: middle, sizes: sizes, hole: hole)
        }
        if let plan = inOneRowAside(width: width, middle: usual, sizes: sizes)
            ?? inOneRowAside(width: width, middle: sizes.middle(0), sizes: sizes) { return plan }
        if let middle = rows({ twoRows(middle: $0, clear: $1, sizes: sizes) }) {
            return inTwoRows(width: width, middle: middle, sizes: sizes)
        }
        return inThreeRows(width: width, usual: usual, sizes: sizes)
    }

    // MARK: - One row

    /// How wide one row is with `clear` between the middle and what stands beside it: twice its wider half.
    private static func oneRow(middle: CGSize, clear: CGFloat, sizes: Sizes) -> CGFloat {
        let left = PolkaSpace.xl + sizes.left.width + clear + beside(sizes.slot)
        let right = clear + sizes.right(nil).width + clear + sizes.edge.width + PolkaSpace.md
        return 2 * max(left, right) + middle.width
    }

    private static func inOneRow(width: CGFloat, middle: CGSize, sizes: Sizes, hole: CGFloat) -> Plan {
        let right = sizes.right(nil)
        let place = (width - middle.width) / 2
        let end = place + middle.width
        let edge = width - PolkaSpace.md - sizes.edge.width
        let spare = edge - end - right.width
        let kept = spare >= hole ? hole : 0
        // Beside the empty place the tempo stands as far as on the notes, up to the edge (R-01); else between the two.
        let tempo = end + min(kept > 0 ? spare - kept : spare / 2, PolkaMeasure.shelfBeside) + kept
        return Plan(rows: [Row(sizes: [(.left, PolkaSpace.xl, sizes.left), slot(before: place, from: PolkaSpace.xl + sizes.left.width + gap, sizes),
                                       (.middle, place, middle), (.right, tempo, right), (.edge, edge, sizes.edge)])],
                    width: width, least: PolkaSize.shelf)
    }

    /// One row of the middle and the tempo alone, the tempo at the right side and the middle as near the screen's middle as
    /// it leaves it; nil where another group stands there or the two do not fit.
    private static func inOneRowAside(width: CGFloat, middle: CGSize, sizes: Sizes) -> Plan? {
        guard sizes.left.width == 0, sizes.slot.width == 0, sizes.edge.width == 0 else { return nil }
        let right = sizes.right(nil)
        let tempo = width - PolkaSpace.sm - right.width
        let place = min((width - middle.width) / 2, tempo - gap - middle.width)
        guard place >= gap else { return nil }
        return Plan(rows: [Row(sizes: [(.middle, place, middle), (.right, tempo, right)])], width: width, least: PolkaSize.shelf)
    }

    // MARK: - More rows

    /// How wide two rows are: the wider of the slot, the middle and the edge, and of the left group and the tempo.
    private static func twoRows(middle: CGSize, clear: CGFloat, sizes: Sizes) -> CGFloat {
        let above = beside(sizes.slot) + middle.width + clear + sizes.edge.width
        return max(above, sizes.left.width + gap + sizes.right(nil).width) + 2 * gap
    }

    private static func inTwoRows(width: CGFloat, middle: CGSize, sizes: Sizes) -> Plan {
        let right = sizes.right(nil)
        let edge = width - gap - sizes.edge.width
        // In the middle of the screen, or as near it as the slot and the edge leave it.
        let place = max(min((width - middle.width) / 2, edge - gap - middle.width), gap + beside(sizes.slot))
        // The canvas's `xxl` from the sides (P-01) where that leaves a target's room between the two, else the least (PS-08).
        let roomy = width - sizes.left.width - right.width >= 2 * PolkaSpace.xxl + PolkaSize.reach
        // Alone under the middle, the tempo stands under its middle (PD-10).
        let side = sizes.left.width == 0 ? (width - right.width) / 2 : roomy ? PolkaSpace.xxl : gap
        return Plan(rows: [Row(sizes: [slot(before: place, from: gap, sizes), (.middle, place, middle), (.edge, edge, sizes.edge)]),
                           Row(sizes: [(.left, side, sizes.left), (.right, width - side - right.width, right)])],
                    width: width)
    }

    private static func inThreeRows(width: CGFloat, usual: CGSize, sizes: Sizes) -> Plan {
        let room = width - 2 * gap
        let middle = usual.width <= room ? usual : sizes.middle(room)
        var rows = [Row(sizes: [(.middle, (width - middle.width) / 2, middle)])]
        let slotFits = sizes.left.width + gap + sizes.slot.width <= room
        rows.append(sides(width, [(.left, sizes.left)] + (slotFits ? [(.slot, sizes.slot)] : [])))
        let slot = slotFits ? [] : [(Group.slot, sizes.slot)]
        // Edge to edge where the least margins do not fit.
        func fits(_ right: CGSize) -> Bool {
            right.width + sizes.edge.width + gap + (slotFits ? 0 : gap + sizes.slot.width) <= width
        }
        let whole = sizes.right(nil)
        let right = fits(whole) ? whole : sizes.right(0)
        if fits(right) {
            rows.append(sides(width, [(.right, right)] + slot + [(.edge, sizes.edge)]))
        } else {
            rows.append(sides(width, [(.right, whole.width <= room ? whole : right)]))
            rows.append(sides(width, slot + [(.edge, sizes.edge)]))
        }
        return Plan(rows: rows, width: width)
    }

    /// Groups from side to side of the shelf, the room left shared between them; one alone at the left.
    private static func sides(_ width: CGFloat, _ groups: [(Group, CGSize)]) -> Row {
        let taken = groups.reduce(0) { $0 + $1.1.width }
        let between = CGFloat(max(groups.count - 1, 1))
        let side = max(min(gap, (width - taken - between * gap) / 2), 0)
        let step = (width - 2 * side - taken) / between
        var x = side
        return Row(sizes: groups.map { group, size in
            defer { x += size.width + step }
            return (group, x, size)
        })
    }

    /// The slot beside the middle's start (`place`), as wide as it would be, from `least` on, and never less than its own.
    private static func slot(before place: CGFloat, from least: CGFloat, _ sizes: Sizes) -> (Group, CGFloat, CGSize) {
        guard sizes.slot.width > 0 else { return (.slot, place, sizes.slot) }
        let width = max(sizes.slot.width, min(sizes.slotMost, place - gap - least))
        return (.slot, place - gap - width, CGSize(width: width, height: sizes.slot.height))
    }

    /// The room a group takes beside its neighbour, its gap with it; none for an empty one.
    private static func beside(_ group: CGSize) -> CGFloat {
        group.width == 0 ? 0 : group.width + gap
    }

    /// The groups of one row, each from its x.
    fileprivate struct Row {
        let sizes: [(Group, CGFloat, CGSize)]
        /// As high as its highest group, and never lower than the shelf's targets.
        var height: CGFloat { max(sizes.map(\.2.height).max() ?? 0, PolkaSize.reach) }
    }
}

extension PolkaShelfLayout.Plan {
    /// `rows` one under another, each group in the middle of its row's height; the shelf at least `least` high.
    fileprivate init(rows: [PolkaShelfLayout.Row], width: CGFloat, least: CGFloat = 0) {
        let gap = rows.count == 1 ? 0 : PolkaShelfLayout.rowGap
        let single = rows.count == 1 ? least : 0
        var frames: [PolkaShelfLayout.Group: CGRect] = [:]
        var top = gap
        for row in rows {
            let height = max(row.height, single)
            for (group, x, size) in row.sizes {
                frames[group] = CGRect(x: x, y: top + (height - size.height) / 2, width: size.width, height: size.height)
            }
            top += height + gap
        }
        self.init(size: CGSize(width: width, height: top), frames: frames)
    }
}
