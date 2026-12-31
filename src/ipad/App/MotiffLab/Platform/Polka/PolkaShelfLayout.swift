import SwiftUI

/// The shelf of a piece screen (kit rules, «Полка „Место в центре“»; canvas NE-06, NE-09, NE-19, NE-32, P-01, PS-09): light
/// (`color.shelf`, the paper «ночью» in the dark theme) under a hairline, always at the bottom, with no words under its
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
            HStack(spacing: PolkaShelfMeasure.edgeGap) { edge() }.frame(maxWidth: .infinity)
        }
        .polkaCatches(overNotes: true)
        .frame(maxWidth: .infinity)
        .background(PolkaColor.shelf.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { PolkaRule(colour: PolkaColor.hair).accessibilityHidden(true) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-shelf")
    }
}

/// Where the shelf's groups stand (PolkaShelfRows gives them in the order of `Group`). It works by the screen's width and by
/// how wide the text size makes the place and the speed, never by what is chosen or sounds, so nothing moves
/// with it:
/// - one row of `size.shelf` from `size.shelf-one-row` on, 1172 (every 11-inch iPad in landscape): the middle exactly in the middle of the
///   screen and the speed 17 after it (NT-02); narrower than the 11-inch the gaps of what sounds give way, never a target. The way
///   back stands between the two while there is one (`hasBack`; NE-27), and only the arrows by the place give it room: the place
///   goes left by 17, nothing else moves;
/// - two rows, `size.shelf-portrait` (portrait, a mini and a 10.2-inch iPad in landscape, half the screen): over the middle, the
///   way back and the edge; under them what sounds with the metronome, and the speed at the other side (P-01, NE-32, NE-33). Where the
///   way back does not fit at the middle's right the middle gives way to the left (a mini upright), and in half the screen it
///   stands at the middle's left (NE-09), the arrows by the place narrower where they must be;
/// - narrower, a third of the screen: the middle; what sounds with the metronome; the way back, the speed and the edge. The speed takes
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
        /// The way back, and in its place on a draft's sheet «Сравнить» with its «^».
        var back = target(PolkaSize.backButton)
        /// Three buttons, of which a PDF alone has the middle one; two on a draft's sheet.
        var edge = target(PolkaShelfMeasure.edgeWidth + 2 * another)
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

    /// The sound, the repeat and the three hands with `between` them.
    private static func left(_ between: CGFloat) -> CGSize {
        target(2 * PolkaSize.reach + PolkaShelfMeasure.hands + 2 * between)
    }

    /// One more button at the edge.
    private static let another = PolkaShelfMeasure.edgeGap + PolkaShelfMeasure.edgeWidth

    private static func target(_ width: CGFloat) -> CGSize { CGSize(width: width, height: PolkaSize.reach) }

    /// Nothing here ever sounds (a piece that is only a PDF), so where there is no room for all the places the empty ones are left
    /// out: upright the metronome, its tempo and the pages are one row (PS-16), and in a third of the screen the metronome, its tempo
    /// and «Инструменты» are one row under the pages (PD-10).
    var alone = false
    /// A draft's sheet (B-11, DR-04): «Сравнить», which is always there, stands where the way back does and is wider, and at the edge are two
    /// buttons, so its one row is laid from its two ends, the middle as near the screen's as they leave it.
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
        // With nothing in it the way back's group is as wide as nothing.
        return Self.plan(width: width, sizes: sizes, alone: alone, hasBack: size(.back, nil).width > 0, draft: draft)
    }

    /// The plan for a shelf `width` wide, or as wide as one row needs (nil).
    static func plan(width: CGFloat?, sizes: Sizes, alone: Bool = false, hasBack: Bool = false, draft: Bool = false) -> Plan {
        var sizes = sizes
        if draft { (sizes.back, sizes.edge) = (target(PolkaShelfMeasure.compare), target(PolkaShelfMeasure.edgeWidth + another)) }
        let middle = sizes.middle(nil)
        let speed = sizes.speed(nil)
        let needed = max(oneRow(middle: middle, sizes: sizes, speed: speed), PolkaSize.shelfOneRow)
        let width = width.flatMap { $0.isFinite ? $0 : nil } ?? needed
        if draft {
            if width >= PolkaSize.shelfOneRow, let plan = inOneRowOfDraft(width: width, sizes: sizes, speed: speed) { return plan }
        } else if width >= needed {
            return inOneRow(width: width, sizes: sizes, speed: speed, hasBack: hasBack)
        }
        if alone, let plan = inOneRowAlone(width: width, sizes: sizes, speed: speed) { return plan }
        // The middle as wide as the way back and the edge leave it, the place itself never narrower.
        let beside = sizes.middle(min(middle.width, width - 2 * gap - sizes.back.width - sizes.edge.width))
        if beside.width >= middle.width - givenToBack, twoRows(middle: beside, sizes: sizes, speed: speed) <= width {
            return inTwoRows(width: width, middle: beside, sizes: sizes, speed: speed)
        }
        return inMoreRows(width: width, usual: middle, sizes: sizes, alone: alone)
    }

    // MARK: - One row

    /// What the arrows and what is between them and the place give the way back (NE-27).
    private static let givenToBack = 2 * (PolkaShelfMeasure.arrow - PolkaShelfMeasure.arrowLeast) + 2 * (PolkaSpace.xs - PolkaSpace.xxs)
    /// Between the way back and the speed.
    private static let afterBack = PolkaSpace.xxs
    /// What sounds and the metronome, `between` them all.
    private static func sounding(_ between: CGFloat) -> CGFloat { left(between).width + between + PolkaShelfMeasure.metronome }

    /// How wide one row is: the middle and twice its wider side, with the least between the targets.
    private static func oneRow(middle: CGSize, sizes: Sizes, speed: CGSize) -> CGFloat {
        let before = sounding(gap) + 2 * gap
        let after = PolkaShelfMeasure.tempoFrom + speed.width + sizes.edge.width + 2 * gap
        return 2 * max(before, after) + middle.width
    }

    private static func inOneRow(width: CGFloat, sizes: Sizes, speed: CGSize, hasBack: Bool) -> Plan {
        let whole = sizes.middle(nil)
        let place = (width - whole.width) / 2
        let between = PolkaSpace.md + sounding(PolkaShelfMeasure.gap) <= place ? PolkaShelfMeasure.gap : gap
        let margin = min(PolkaSpace.md, place - sounding(between))
        let left = left(between), edge = sizes.edge, back = sizes.back
        let end = place + whole.width
        let middle = hasBack ? sizes.middle(whole.width - givenToBack) : whole
        let tempo = end + PolkaShelfMeasure.tempoFrom
        let edgeMargin = min(PolkaSpace.md, width - tempo - speed.width - edge.width - afterBack)
        var groups: [(Group, CGFloat, CGSize)] = [
            (.left, margin, left), (.metronome, margin + left.width + between, target(PolkaShelfMeasure.metronome)),
            (.middle, place, middle), (.speed, tempo, speed), (.edge, width - edgeMargin - edge.width, edge)
        ]
        if hasBack { groups.append((.back, tempo - afterBack - back.width, back)) }
        return Plan(rows: [Row(sizes: groups)], width: width, least: PolkaSize.shelf)
    }

    /// One row of a draft's sheet: what sounds and the metronome from the left, the speed after «Сравнить», the edge from the right; the least
    /// margins and gaps where the usual leave the place no room; nil where these do not either.
    private static func inOneRowOfDraft(width: CGFloat, sizes: Sizes, speed: CGSize) -> Plan? {
        let whole = sizes.middle(nil)
        let (back, edge) = (sizes.back, sizes.edge)
        for (margin, between) in [(PolkaSpace.md, PolkaShelfMeasure.gap), (gap, gap)] {
            let from = margin + sounding(between) + gap
            let to = width - margin - edge.width - gap - speed.width - gap - back.width - gap
            guard to - from >= whole.width - givenToBack else { continue }
            let middle = sizes.middle(min(whole.width, to - from))
            let place = min(max((width - middle.width) / 2, from), to - middle.width)
            let compare = place + middle.width + gap, tempo = compare + back.width + gap
            let left = left(between)
            return Plan(rows: [Row(sizes: [(.left, margin, left), (.metronome, margin + left.width + between, target(PolkaShelfMeasure.metronome)),
                                           (.middle, place, middle), (.back, compare, back), (.speed, tempo, speed),
                                           (.edge, width - margin - edge.width, edge)])], width: width, least: PolkaSize.shelf)
        }
        return nil
    }

    /// One row of a PDF alone upright (PS-16): the metronome and its tempo at the left, the pages as near the screen's middle as these
    /// leave them, and «Инструменты», in the middle of the edge, where two rows have it; the metronome narrow and at the least margin
    /// where it does not fit otherwise (a mini upright), and then the arrows by the pages too; nil where that does not either.
    private static func inOneRowAlone(width: CGFloat, sizes: Sizes, speed: CGSize) -> Plan? {
        let edge = sizes.edge
        let tools = width - gap - (edge.width + PolkaShelfMeasure.edgeWidth) / 2
        for (margin, click) in [(PolkaSpace.md, target(PolkaShelfMeasure.metronome)), (gap, narrow.metronome)] {
            let tempo = margin + click.width + gap
            let from = tempo + speed.width + gap
            let whole = sizes.middle(nil), middle = click.width < PolkaShelfMeasure.metronome ? sizes.middle(min(whole.width, tools - gap - from)) : whole
            let place = min(max((width - middle.width) / 2, from), tools - gap - middle.width)
            guard place >= from else { continue }
            return Plan(rows: [Row(sizes: [(.metronome, margin, click), (.speed, tempo, speed), (.middle, place, middle),
                                           (.edge, tools, target(PolkaShelfMeasure.edgeWidth))])], width: width, least: PolkaSize.shelf)
        }
        return nil
    }

    // MARK: - More rows

    /// The narrow form of what sounds and the metronome, side by side.
    private static let narrow = (left: left(gap), metronome: target(PolkaShelfMeasure.metronomeNarrow))
    private static let narrowWidth = narrow.left.width + gap + narrow.metronome.width

    /// How wide the upper of two rows is with the way back at the middle's right.
    private static func above(_ middle: CGSize, _ sizes: Sizes) -> CGFloat {
        gap + middle.width + gap + sizes.back.width + gap + sizes.edge.width + gap
    }

    /// How wide two rows are, the way back at the middle's left, where it needs the least.
    private static func twoRows(middle: CGSize, sizes: Sizes, speed: CGSize) -> CGFloat {
        max(middle.width + sizes.back.width + sizes.edge.width, narrowWidth + speed.width) + 2 * gap
    }

    private static func inTwoRows(width: CGFloat, middle: CGSize, sizes: Sizes, speed: CGSize) -> Plan {
        let (back, edge) = (sizes.back, sizes.edge)
        let side = width - gap - edge.width
        let centred = (width - middle.width) / 2
        // In the middle of the screen, or as near it as what stands beside it leaves it.
        let onTheRight = above(middle, sizes) <= width
        let place = onTheRight ? min(centred, side - 2 * gap - back.width - middle.width) : max(min(centred, side - middle.width), gap + back.width)
        let upper = Row(sizes: [(.middle, place, middle), (.back, onTheRight ? place + middle.width + gap : gap, back), (.edge, side, edge)])
        // The canvas's `xxl` from the sides (P-01) where that leaves a target's room between the two, else the least (NE-09).
        let wide = (left: left(PolkaShelfMeasure.gap), metronome: target(PolkaShelfMeasure.metronome))
        let roomy = width - wide.left.width - PolkaShelfMeasure.gap - wide.metronome.width - speed.width >= 2 * PolkaSpace.xxl + PolkaSize.reach
        let (form, between, margin) = roomy ? (wide, PolkaShelfMeasure.gap, PolkaSpace.xxl) : (narrow, gap, gap)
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
        if alone { return Plan(rows: [first] + row([(.metronome, narrow.metronome)], [(.edge, target(PolkaShelfMeasure.edgeWidth))]), width: width) }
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
