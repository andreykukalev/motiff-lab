import SwiftUI

/// The shelf of a piece screen (kit rules, «Лист на пюпитре» and «Весь холст в виде «Лист на пюпитре»», 21.12; canvas
/// PS-01, PS-02, R-01, P-01): light (`color.shelf`, the paper «ночью» in the dark theme) under a hairline, always at the
/// bottom, with no words under its icons. Three groups: the place's on the left (`leading`), the centre's set, which is
/// the same in every state and stands in the middle whatever the sides hold (brief 6.8.4 item 13), and the screen's own
/// on the right (`trailing`). Each view of `centre` is one group of the set, never broken. Where the three do not fit
/// one row (portrait, a narrow window), the sides stand in a row over the centre, and the centre's groups go on to
/// further rows (PolkaShelfLayout): nothing goes into «Ещё». Where the centre would need a second row of its own, a
/// group that has a lesser form takes it first (the speed as its number alone, canvas R-07). `reserve` is the most the
/// left group takes in any state, so the rows are the same whatever is chosen.
struct PolkaShelfRows<Leading: View, Centre: View, Trailing: View>: View {
    let reserve: CGFloat
    let leading: () -> Leading
    let centre: () -> Centre
    let trailing: () -> Trailing

    init(reserve: CGFloat, @ViewBuilder leading: @escaping () -> Leading, @ViewBuilder centre: @escaping () -> Centre,
         @ViewBuilder trailing: @escaping () -> Trailing) {
        self.reserve = reserve
        self.leading = leading
        self.centre = centre
        self.trailing = trailing
    }

    var body: some View {
        PolkaShelfLayout(reserve: reserve) {
            HStack(spacing: 0) { leading() }
            HStack(spacing: PolkaSpace.md) { trailing() }
            centre()
        }
        .padding(.horizontal, PolkaSpace.lg)
        .frame(maxWidth: .infinity)
        .background(PolkaColor.shelf.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { PolkaRule(colour: PolkaColor.hair).accessibilityHidden(true) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-shelf")
    }
}

/// Where the shelf's groups stand (PolkaShelfRows): the first view is the left group, the second the right one, the
/// rest the centre's groups in order. One row of `size.shelf` while the centre fits in the middle between two sides of
/// one width; else the sides in a row of their own (the right group under the left one where they do not fit side by
/// side) and under them the centre's groups, as many to a row as fit, each row in the middle; where they do not fit
/// one row as they are and do at their least widths, they stand in that one row at their least (kit rules, «Ответы
/// агенту реализации» of 22.12, canvas R-07: the recording's shelf in portrait and in half the screen is two rows, in
/// half the screen the speed is its number alone; no target is made smaller). The left group is given no more than the
/// room beside the centre, so it gives way and the centre never moves.
struct PolkaShelfLayout: Layout {
    var reserve: CGFloat = 0

    /// The shelf's size and each view's frame in it, in the order of the views.
    struct Plan: Equatable {
        var size: CGSize
        var frames: [CGRect]
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        plan(width: proposal.width, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let plan = plan(width: bounds.width, subviews: subviews)
        for (subview, frame) in zip(subviews, plan.frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                          proposal: ProposedViewSize(frame.size))
        }
    }

    private func plan(width: CGFloat?, subviews: Subviews) -> Plan {
        guard subviews.count >= 2 else { return Plan(size: .zero, frames: []) }
        let narrowest = ProposedViewSize(width: 0, height: nil)
        let least = subviews[0].sizeThatFits(narrowest).width
        let centre = subviews.dropFirst(2)
        return Self.plan(width: width ?? .infinity, reserve: max(reserve, least),
                         leading: subviews[0].sizeThatFits(.unspecified), trailing: subviews[1].sizeThatFits(.unspecified),
                         centre: centre.map { $0.sizeThatFits(.unspecified) }, narrow: centre.map { $0.sizeThatFits(narrowest) })
    }

    /// The plan for a shelf `width` wide: `reserve` is the least room the left group needs in any state, `leading` and
    /// `trailing` the sides as they would be with all the room, `centre` the centre's groups and `narrow` the same
    /// groups at their least widths (nil: they have no lesser form).
    static func plan(width: CGFloat, reserve: CGFloat, leading: CGSize, trailing: CGSize, centre: [CGSize],
                     narrow: [CGSize]? = nil, gap: CGFloat = PolkaSpace.md) -> Plan {
        let centreWidth = span(of: centre, gap: gap)
        let side = max(reserve, trailing.width)
        guard 2 * (side + gap) + centreWidth > width else {
            let full = width.isFinite ? width : 2 * (max(side, leading.width) + gap) + centreWidth
            let height = max(([leading, trailing] + centre).map(\.height).max() ?? 0, PolkaSize.shelf)
            let beside = (full - centreWidth) / 2 - gap
            var frames = [CGRect(x: 0, y: 0, width: min(leading.width, beside), height: height),
                          CGRect(x: full - trailing.width, y: 0, width: trailing.width, height: height)]
            frames += row(centre, in: full, top: 0, height: height, gap: gap)
            return Plan(size: CGSize(width: full, height: height), frames: frames)
        }
        // R-07: one row of the centre under the sides, with the speed as its number alone, before a row more.
        let fitting = narrow.flatMap { centreWidth > width && span(of: $0, gap: gap) <= width ? $0 : nil }
        return folded(width: width, reserve: reserve, leading: leading, trailing: trailing, centre: fitting ?? centre, gap: gap)
    }

    /// How wide `groups` are side by side.
    private static func span(of groups: [CGSize], gap: CGFloat) -> CGFloat {
        groups.reduce(0) { $0 + $1.width } + gap * CGFloat(max(groups.count - 1, 0))
    }

    /// The sides over the centre: the sides' row (two rows where they do not fit side by side), then the centre's rows.
    private static func folded(width: CGFloat, reserve: CGFloat, leading: CGSize, trailing: CGSize, centre: [CGSize],
                               gap: CGFloat) -> Plan {
        let together = trailing.width == 0 || reserve + gap + trailing.width <= width
        let sideHeight = max(leading.height, PolkaSize.reach)
        let beside = together && trailing.width > 0 ? width - trailing.width - gap : width
        var frames = [CGRect(x: 0, y: 0, width: min(leading.width, max(beside, 0)), height: sideHeight)]
        var top = sideHeight
        if together {
            frames.append(CGRect(x: width - trailing.width, y: 0, width: trailing.width, height: sideHeight))
        } else {
            let height = max(trailing.height, PolkaSize.reach)
            frames.append(CGRect(x: max(width - trailing.width, 0), y: top, width: min(trailing.width, width), height: height))
            top += height
        }
        var from = 0
        while from < centre.count {
            var to = from + 1
            var used = centre[from].width
            while to < centre.count, used + gap + centre[to].width <= width {
                used += gap + centre[to].width
                to += 1
            }
            let groups = Array(centre[from..<to])
            let height = max(groups.map(\.height).max() ?? 0, PolkaSize.reach)
            frames += row(groups, in: width, top: top, height: height, gap: gap)
            top += height
            from = to
        }
        return Plan(size: CGSize(width: width, height: top), frames: frames)
    }

    /// Groups side by side in the middle of `width`, each in the middle of the row's `height`.
    private static func row(_ groups: [CGSize], in width: CGFloat, top: CGFloat, height: CGFloat, gap: CGFloat) -> [CGRect] {
        var x = max((width - span(of: groups, gap: gap)) / 2, 0)
        return groups.map { group in
            defer { x += group.width + gap }
            return CGRect(x: x, y: top + (height - group.height) / 2, width: group.width, height: group.height)
        }
    }
}

/// An icon alone on the shelf (kit rules, «Лист на пюпитре»: no words under the icons, targets `size.reach`): an icon of
/// 26 in a target of 64, `ink` on the light shelf, pressed `surface-2`. `selected` is on (the repeat, an open panel, the
/// recording's open end, a chip of what is on): filled `band` in an `edge` frame, read by VoiceOver as selected.
/// `dimmed`, it has nothing to do now but still takes a press, which says why (the phrase arrows with no own phrases);
/// with `unavailable` it cannot act and says why. Its name is VoiceOver's and the pointer's hover hint, unless
/// `pointerHint` gives the pointer other words («+1 перед местом», where the name says «такт») or none ("": «Отсюда»
/// and «Досюда» are words for VoiceOver alone; kit, «Такты числами»); `hint` says what a press does now. `size` and
/// `iconSize` are another target's and icon's (the cross of the place, 52×64; «Отсюда» and «Досюда», an icon of 28 in
/// the shelf's target of 64, kit «Запись: отрезок, курсор, скорость»; a chip, 44 with an icon of 22).
struct PolkaShelfIconButton: View {
    let icon: PolkaIconName
    let title: String
    var hint = ""
    var selected = false
    var dimmed = false
    var unavailable: String?
    var pointerHint: String?
    var size = CGSize(width: PolkaSize.reach, height: PolkaSize.reach)
    var iconSize = PolkaMeasure.iconShelf
    let action: () -> Void

    var body: some View {
        let hover = pointerHint ?? title
        let button = Button(action: action) {
            PolkaIcon(icon, size: iconSize)
        }
        .buttonStyle(PolkaShelfIconStyle(selected: selected, dimmed: dimmed, size: size))
        .polkaUnavailable(unavailable, hint: hint)
        .accessibilityLabel(title)
        .polkaSelected(selected)
        if hover.isEmpty { button } else { button.help(hover) }
    }
}

/// The icon button's colours in each state.
struct PolkaShelfIconStyle: ButtonStyle {
    let selected: Bool
    var dimmed = false
    var size = CGSize(width: PolkaSize.reach, height: PolkaSize.reach)

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(selected: selected, dimmed: dimmed, state: state, size: size) { configuration.label }
        }
    }

    static func look<Label: View>(selected: Bool, dimmed: Bool = false, state: PolkaControlState,
                                  size: CGSize = CGSize(width: PolkaSize.reach, height: PolkaSize.reach),
                                  @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        let quiet = dimmed || !state.enabled
        let lit = selected && !quiet
        return label()
            .foregroundStyle(quiet ? PolkaColor.nodata : PolkaColor.ink)
            .frame(width: size.width, height: size.height)
            .background(lit ? PolkaColor.band : state.pressed ? PolkaColor.surface2 : Color.clear, in: shape)
            .overlay { shape.strokeBorder(lit ? PolkaColor.edge : Color.clear, lineWidth: PolkaMeasure.placeEdge) }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.xl)
    }
}

/// Play (kit rules, «Лист на пюпитре»): a circle of `size.play`, an `ink` outline with the play icon while the sound
/// stands, filled brass with the pause icon in `on-brass` while it plays. It cannot act in `nodata` with a `hair` ring,
/// as the kit's «Недоступное» says for any control; while the finger is on it, it takes `surface-2`, playing
/// `state.play-pressed` («Нажатие и включение»).
struct PolkaPlayButton: View {
    let playing: Bool
    /// What it does now, the caller's words: «Слушать место», «Пауза».
    let title: String
    var unavailable: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PolkaIcon(playing ? .pause : .play, size: PolkaMeasure.iconShelf)
        }
        .buttonStyle(PolkaPlayStyle(playing: playing))
        .polkaUnavailable(unavailable)
        .help(title)
        .accessibilityLabel(title)
    }
}

struct PolkaPlayStyle: ButtonStyle {
    let playing: Bool

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(playing: playing, state: state) { configuration.label }
        }
    }

    static func look<Label: View>(playing: Bool, state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let sounding = playing && state.enabled
        let pressed = sounding ? PolkaColor.statePlayPressed : PolkaColor.surface2
        let fill = state.pressed && state.enabled ? pressed : sounding ? PolkaColor.brass : Color.clear
        let ring = !state.enabled ? PolkaColor.hair : sounding ? Color.clear : PolkaColor.ink
        return label()
            .foregroundStyle(!state.enabled ? PolkaColor.nodata : sounding ? PolkaColor.onBrass : PolkaColor.ink)
            .frame(width: PolkaSize.play, height: PolkaSize.play)
            .background(fill, in: Circle())
            .overlay { Circle().strokeBorder(ring, lineWidth: PolkaMeasure.selectedBorder) }
            .contentShape(Circle())
            .polkaFocusRing(state.focused, cornerRadius: PolkaSize.play / 2)
    }
}

/// The first group of the shelf's centre (kit rules, «Лист на пюпитре»: «фраза назад», звук и остановка, «фраза
/// вперёд»): an arrow, Play and an arrow, the same on the notes' shelf (the neighbouring own phrases) and the
/// recording's (the saved segments). An arrow is always there: with nothing to go to it is `dimmed`, and its name and
/// its press say so.
struct PolkaShelfTransport: View {
    struct Arrow {
        let title: String
        var hint = ""
        var dimmed = false
        var unavailable: String?
        let perform: () -> Void

        /// Its name for VoiceOver and a pointer: dimmed, the name itself says why, «Предыдущая фраза. Своих фраз нет»
        /// (kit rules, «Ответы агенту реализации» of 22.12; canvas B-01, B-02), on the notes and on a recording alike.
        var name: String {
            dimmed && !hint.isEmpty ? "\(title). \(hint)" : title
        }
    }

    let previous: Arrow
    let next: Arrow
    let playing: Bool
    /// What Play does now.
    let playTitle: String
    var unavailable: String?
    let play: () -> Void

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            arrow(.prev, previous)
            PolkaPlayButton(playing: playing, title: playTitle, unavailable: unavailable, action: play)
            arrow(.next, next)
        }
    }

    private func arrow(_ icon: PolkaIconName, _ arrow: Arrow) -> some View {
        PolkaShelfIconButton(icon: icon, title: arrow.name, hint: arrow.dimmed ? "" : arrow.hint, dimmed: arrow.dimmed,
                             unavailable: arrow.unavailable, action: arrow.perform)
    }
}
