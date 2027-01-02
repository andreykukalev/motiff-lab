import SwiftUI

/// The shelf of a piece screen (kit rules, «Полка „Место в центре“»; canvas NE-06, NE-09, NE-19, NE-32, P-01, PS-09): light
/// (`color.paper`) under a hairline, always at the bottom, with no words under its
/// icons. The groups are the same over the notes, a PDF and a recording, in one order: what sounds (`left`: the sound, the
/// repeat, the hands), the `metronome`, the place between its arrows (`middle`), the way `back`, the `speed` and the screen's own
/// three buttons (`edge`). Each has its place whether or not the screen has anything to put there: a button two views have never
/// moves between them, and what one has not leaves its place empty. Where the places are is PolkaShelfLayout's.
/// `left` fills its place, its own spacers sharing the room between its buttons.
struct PolkaShelfRows<Left: View, Click: View, Middle: View, Back: View, Speed: View, Edge: View>: View {
    /// Nothing here ever sounds (PolkaShelfLayout.alone).
    var alone = false
    /// A draft's sheet (PolkaShelfLayout.draft).
    var draft = false
    @ViewBuilder let left: () -> Left
    @ViewBuilder let metronome: () -> Click
    @ViewBuilder let middle: () -> Middle
    @ViewBuilder let back: () -> Back
    @ViewBuilder let speed: () -> Speed
    @ViewBuilder let edge: () -> Edge

    var body: some View {
        PolkaShelfLayout(alone: alone, draft: draft) {
            HStack(spacing: 0) { left() }.frame(maxWidth: .infinity)
            HStack(spacing: 0) { metronome() }.frame(maxWidth: .infinity)
            middle()
            HStack(spacing: 0) { back() }.frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 0) { speed() }
            HStack(spacing: 0) { edge() }.frame(maxWidth: .infinity)
        }
        .polkaCatches(overNotes: true)
        .frame(maxWidth: .infinity)
        .background(PolkaColor.paper.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { PolkaRule(colour: PolkaColor.line).accessibilityHidden(true) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-shelf")
    }
}

/// Where the shelf's groups stand (PolkaShelfRows gives them in the order of `Group`). It works by the screen's width and by
/// how wide the text size makes the place and the speed, never by what is chosen or sounds, so nothing moves
/// with it: what a state has not leaves its place empty, the hints' too:
/// - one row of `size.shelf` from `size.shelf-one-row` on, 1172 (every 11-inch iPad in landscape): the middle exactly in the middle of the
///   screen, the hints («Подсказка», `back`) right after it, then the speed (NT-02, NE-27);
/// - two rows, `size.shelf-portrait` (portrait, a mini and a 10.2-inch iPad in landscape, half the screen): over the middle, the
///   hints and the edge; under them what sounds with the metronome, and the speed at the other side (P-01, NE-32, NE-33). Where the
///   hints do not fit at the middle's right the middle gives way to the left (a mini upright), and in half the screen the hints
///   stand at the middle's left;
/// - narrower, a third of the screen: the middle; what sounds with the metronome; the hints, the speed and the edge. The speed takes
///   its lesser form, the number alone, only here and only where it does not fit.
/// Nothing goes into «Ещё».
struct PolkaShelfLayout: Layout {
    enum Group: Int, CaseIterable {
        case left, metronome, middle, back, speed, edge
    }

    /// The two groups whose words the text size makes wider, in the width offered them, with all the room (nil) or the least (0);
    /// the others are targets of one size.
    struct Sizes {
        var middle: (CGFloat?) -> CGSize
        var speed: (CGFloat?) -> CGSize
        /// What stands after the last arrow: «Подсказка», and on a draft's sheet «Сравнить» with its «^».
        var back = target(PolkaSize.backButton)
        /// Three buttons, of which a PDF alone has the middle one; two on a draft's sheet.
        var edge = target(PolkaSize.shelfIcon + 2 * PolkaSize.shelfIcon)
    }

    /// The shelf's size and each group's frame in it.
    struct Plan: Equatable {
        var size: CGSize
        var frames: [Group: CGRect]

        subscript(_ group: Group) -> CGRect { frames[group] ?? .zero }
    }

    /// The least between two groups and from the sides.
    static let gap = PolkaSpace.xs
    /// Between two rows; what is left of `size.shelf-portrait` is over and under them.
    static let rowGap = PolkaSpace.md
    static let rowMargin = (PolkaSize.shelfPortrait - 2 * PolkaSize.reach - rowGap) / 2

    /// The sound, the repeat and the three hands with `between` them.
    private static func left(_ between: CGFloat) -> CGSize {
        target(2 * PolkaSize.reach + PolkaSize.shelfHands + 2 * between)
    }

    private static func target(_ width: CGFloat) -> CGSize { CGSize(width: width, height: PolkaSize.reach) }

    /// Nothing here ever sounds (a piece that is only a PDF), so where there is no room for all the places the empty ones are left
    /// out: upright the metronome, its tempo and the pages are one row (PS-16), and in a third of the screen the metronome, its tempo
    /// and «Инструменты» are one row under the pages (PD-10).
    var alone = false
    /// A draft's sheet (B-11, DR-04): «Сравнить», which is always there, stands where the hints do, and at the edge are two
    /// buttons, so the speed stands nearer the middle than over the notes.
    var draft = false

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
        let sizes = Sizes(middle: { size(.middle, $0) }, speed: { size(.speed, $0) })
        return Self.plan(width: width, sizes: sizes, alone: alone, draft: draft)
    }

    /// The plan for a shelf `width` wide, or as wide as one row needs (nil).
    static func plan(width: CGFloat?, sizes: Sizes, alone: Bool = false, draft: Bool = false) -> Plan {
        var sizes = sizes
        if draft { (sizes.back, sizes.edge) = (target(PolkaShelfMeasure.compare), target(2 * PolkaSize.shelfIcon)) }
        let middle = sizes.middle(nil)
        let speed = sizes.speed(nil)
        let needed = max(oneRow(middle: middle, sizes: sizes, speed: speed), PolkaSize.shelfOneRow)
        let width = width.flatMap { $0.isFinite ? $0 : nil } ?? needed
        if width >= needed { return inOneRow(width: width, sizes: sizes, speed: speed, draft: draft) }
        if alone, let plan = inOneRowAlone(width: width, sizes: sizes, speed: speed) { return plan }
        if twoRows(middle: middle, sizes: sizes, speed: speed) <= width {
            return inTwoRows(width: width, middle: middle, sizes: sizes, speed: speed)
        }
        return inMoreRows(width: width, usual: middle, sizes: sizes, alone: alone)
    }

    // MARK: - One row

    /// What sounds and the metronome, the usual gap between them all.
    private static let sounding = left(PolkaSpace.sm).width + PolkaSpace.sm + PolkaSize.metronomeGroup

    /// How wide one row is: the middle and twice its wider side, with the least between the targets.
    private static func oneRow(middle: CGSize, sizes: Sizes, speed: CGSize) -> CGFloat {
        let before = PolkaSpace.md + sounding + PolkaSpace.sm
        let after = PolkaSpace.xxs + sizes.back.width + speed.width + sizes.edge.width + PolkaShelfMeasure.edgeMargin
        return 2 * max(before, after) + middle.width
    }

    private static func inOneRow(width: CGFloat, sizes: Sizes, speed: CGSize, draft: Bool) -> Plan {
        let (middle, back, edge) = (sizes.middle(nil), sizes.back, sizes.edge)
        let place = (width - middle.width) / 2
        let side = width - PolkaShelfMeasure.edgeMargin - edge.width
        // A draft's «Сравнить» is always there and stands apart as the other buttons do (B-11).
        let way = place + middle.width + (draft ? PolkaSpace.sm : PolkaSpace.xxs)
        // Near 1172 the gaps on both sides of the speed give way alike, never a target.
        let spare = max(side - speed.width - way - back.width, 0)
        let tempo = way + back.width + min(PolkaSpace.sm, max(spare - gap, spare / 2))
        return Plan(rows: [Row(sizes: [(.left, PolkaSpace.md, left(PolkaSpace.sm)),
                                       (.metronome, PolkaSpace.md + sounding - PolkaSize.metronomeGroup, target(PolkaSize.metronomeGroup)),
                                       (.middle, place, middle), (.back, way, back), (.speed, tempo, speed), (.edge, side, edge)])],
                    width: width, least: PolkaSize.shelf)
    }

    /// One row of a PDF alone upright (PS-16): the metronome and its tempo at the left, the pages as near the screen's middle as these
    /// leave them, and «Инструменты», in the middle of the edge, where two rows have it; the metronome narrow and at the least margin
    /// where it does not fit otherwise (a mini upright); nil where that does not either.
    private static func inOneRowAlone(width: CGFloat, sizes: Sizes, speed: CGSize) -> Plan? {
        let tools = width - PolkaShelfMeasure.edgeMargin - 2 * PolkaSize.shelfIcon
        for (margin, click) in [(PolkaSpace.sm, target(PolkaSize.metronomeGroup)), (gap, narrow.metronome)] {
            let tempo = margin + click.width + margin
            let from = tempo + speed.width + margin
            let middle = sizes.middle(nil)
            let place = min(max((width - middle.width) / 2, from), tools - gap - middle.width)
            guard place >= from else { continue }
            return Plan(rows: [Row(sizes: [(.metronome, margin, click), (.speed, tempo, speed), (.middle, place, middle),
                                           (.edge, tools, target(PolkaSize.shelfIcon))])], width: width, least: PolkaSize.shelf)
        }
        return nil
    }

    // MARK: - More rows

    /// The narrow form of what sounds and the metronome, side by side.
    private static let narrow = (left: left(gap), metronome: target(PolkaSize.metronomeGroupHalf))
    private static let narrowWidth = narrow.left.width + gap + narrow.metronome.width

    /// How wide two rows are, the hints at either side of the middle.
    private static func twoRows(middle: CGSize, sizes: Sizes, speed: CGSize) -> CGFloat {
        max(2 * gap + sizes.back.width + middle.width + gap + sizes.edge.width + PolkaShelfMeasure.edgeMargin, narrowWidth + gap + speed.width + 2 * gap)
    }

    private static func inTwoRows(width: CGFloat, middle: CGSize, sizes: Sizes, speed: CGSize) -> Plan {
        let (back, edge) = (sizes.back, sizes.edge)
        let side = width - PolkaShelfMeasure.edgeMargin - edge.width
        let centred = (width - middle.width) / 2
        // The canvas's `xxl` from the sides (P-01) where that leaves a target's room between what sounds and the speed, else the least (NE-09);
        // there, in half the screen, the hints are at the middle's left.
        let roomy = width - sounding - speed.width >= 2 * PolkaSpace.xxl + PolkaSize.reach
        // In the middle of the screen, or as near it as what stands beside it leaves it.
        let place = roomy ? min(centred, side - back.width - PolkaSpace.sm - middle.width) : max(min(centred, side - gap - middle.width), 2 * gap + back.width)
        let upper = Row(sizes: [(.middle, place, middle), (.back, roomy ? place + middle.width + PolkaSpace.sm : gap, back), (.edge, side, edge)])
        let form = roomy ? (left: left(PolkaSpace.sm), metronome: target(PolkaSize.metronomeGroup)) : narrow
        let (between, margin) = roomy ? (PolkaSpace.sm, PolkaSpace.xxl) : (gap, gap)
        let lower = Row(sizes: [(.left, margin, form.left), (.metronome, margin + form.left.width + between, form.metronome),
                                (.speed, width - margin - speed.width, speed)])
        return Plan(rows: [upper, lower], width: width)
    }

    private static func inMoreRows(width: CGFloat, usual: CGSize, sizes: Sizes, alone: Bool) -> Plan {
        let (back, edge) = (sizes.back, sizes.edge)
        let room = width - 2 * gap
        let middle = usual.width <= room ? usual : sizes.middle(room)
        let first = Row(sizes: [(.middle, (width - middle.width) / 2, middle)])
        let whole = sizes.speed(nil)
        /// A row of `before`, the speed and `after`, edge to edge where the least margins do not fit; without the speed, which then has a
        /// row of its own, where even its lesser form does not.
        func row(_ before: [(Group, CGSize)], _ after: [(Group, CGSize)] = []) -> [Row] {
            let taken = (before + after).reduce(0) { $0 + $1.1.width }
            if let speed = [whole, sizes.speed(0)].first(where: { taken + $0.width <= width }) {
                return [sides(width, before + [(.speed, speed)] + after)]
            }
            return [sides(width, [(.speed, whole.width <= room ? whole : sizes.speed(0))]), sides(width, before + after)]
        }
        if alone { return Plan(rows: [first] + row([(.metronome, narrow.metronome)], [(.edge, target(PolkaSize.shelfIcon))]), width: width) }
        if narrowWidth <= width {
            let side = min(gap, (width - narrowWidth) / 2)
            let sounds = Row(sizes: [(.left, side, narrow.left), (.metronome, side + narrow.left.width + gap, narrow.metronome)])
            return Plan(rows: [first, sounds] + row([(.back, back)], [(.edge, edge)]), width: width)
        }
        return Plan(rows: [first, sides(width, [(.left, narrow.left)])] + row([(.metronome, narrow.metronome)])
                        + [sides(width, [(.back, back), (.edge, edge)])], width: width)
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
        let (margin, gap) = rows.count == 1 ? (0, 0) : (PolkaShelfLayout.rowMargin, PolkaShelfLayout.rowGap)
        let single = rows.count == 1 ? least : 0
        var frames: [PolkaShelfLayout.Group: CGRect] = [:]
        var top = margin
        for row in rows {
            let height = max(row.height, single)
            for (group, x, size) in row.sizes {
                frames[group] = CGRect(x: x, y: top + (height - size.height) / 2, width: size.width, height: size.height)
            }
            top += height + gap
        }
        self.init(size: CGSize(width: width, height: top - gap + margin), frames: frames)
    }
}
