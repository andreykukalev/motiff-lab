import SwiftUI

/// Segments (kit rules, «Компоненты и состояния»; `size.segment-group`, `size.segment`): a group in a `control-border`
/// frame, 52 high, on `paper`, of segments 44 high in the `label` style; the chosen one white in an `ink` outline of
/// `selected-border` («Весь холст в виде «Лист на пюпитре»», 21.12: «выбранный сегмент белый с чернильным контуром»; no
/// dark fill, whatever the canvas still draws on B-96, B-102, B-147) and read by VoiceOver as selected. The group is
/// named for VoiceOver («Какая рука звучит»). `oval`, it stands in a row of ovals (canvas L2-01, `PolkaOvalStyle`): as
/// high as they are, 44, each segment touched on all of that height and drawn a little inside it.
struct PolkaSegments<Value: Hashable>: View {
    let name: String
    let options: [PolkaOption<Value>]
    @Binding var selection: Value
    var oval = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: oval ? PolkaSize.controlCompact : PolkaRadius.md)
        PolkaSegmentsRow(spacing: oval ? 0 : PolkaSpace.xxs) {
            ForEach(options) { option in
                let chosen = option.value == selection
                Button { selection = option.value } label: {
                    let title = Text(option.title).polkaText(PolkaType.label).lineLimit(1)
                    // The room beside the title gives way before the title does: seven steps of «Скорость» share a
                    // popover's width, and «100» was cut to «…» between its sides (screens of 16 December).
                    ViewThatFits(in: .horizontal) {
                        title.padding(.horizontal, oval ? PolkaSpace.lg : PolkaSpace.md)
                        title
                    }
                    .frame(maxWidth: .infinity, minHeight: PolkaSize.segment)
                }
                .buttonStyle(PolkaSegmentStyle(chosen: chosen, oval: oval))
                .polkaSelected(chosen)
                .accessibilityLabel(option.spoken ?? option.title)
            }
        }
        .padding(oval ? 0 : PolkaSpace.xs)
        .frame(minHeight: oval ? PolkaSize.controlCompact : PolkaSize.segmentGroup)
        .background(PolkaColor.paper, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }
}

/// Segments side by side, each as wide as its words with the kit's room beside them and the room left shared equally;
/// short of room, each gives up the same share of its own, and a title gives up its side room before its words
/// (`PolkaSegments`). As wide as it is offered, as `PolkaSegments` always was. Equal widths left «Две рядом» touching its
/// sides beside «Целиком» (S11 of the 1.22 screen check). The ramp's numbers share their row the same way
/// (`PolkaRampNumbers`).
struct PolkaSegmentsRow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let wanted = sizes.map(\.width).reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0))
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? wanted
        return CGSize(width: width, height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = Self.widths(subviews.map { $0.sizeThatFits(.unspecified).width }, spacing: spacing, room: bounds.width)
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }

    /// Each segment's width in `room` (its whole width, spaces between included): its own and an equal share of what is
    /// left, or its own less the same share of it when they do not fit.
    static func widths(_ own: [CGFloat], spacing: CGFloat, room: CGFloat) -> [CGFloat] {
        guard !own.isEmpty else { return own }
        let free = room - spacing * CGFloat(own.count - 1)
        let wanted = own.reduce(0, +)
        guard wanted > 0 else { return own.map { _ in max(free, 0) / CGFloat(own.count) } }
        if free >= wanted { return own.map { $0 + (free - wanted) / CGFloat(own.count) } }
        return own.map { $0 * max(free, 0) / wanted }
    }
}

/// One segment's colours in each state.
struct PolkaSegmentStyle: ButtonStyle {
    let chosen: Bool
    var oval = false

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(chosen: chosen, oval: oval, state: state) { configuration.label }
        }
    }

    static func look<Label: View>(chosen: Bool, oval: Bool, state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let radius = oval ? PolkaSize.controlCompact : PolkaRadius.sm
        let shape = RoundedRectangle(cornerRadius: radius).inset(by: oval ? PolkaSpace.xs : 0)
        return label()
            .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
            .background(chosen ? PolkaColor.paper : state.pressed ? PolkaColor.surface2 : Color.clear, in: shape)
            .overlay { shape.strokeBorder(chosen ? PolkaColor.ink : Color.clear, lineWidth: PolkaMeasure.selectedBorder) }
            .contentShape(Rectangle())
            .polkaFocusRing(state.focused, cornerRadius: radius)
    }
}

/// One of a few side by side on a plate of `surface-2` (PS-01's three hands, PS-12's «PDF | Ноты»), as large as its label:
/// chosen, on `paper` in an `ink` frame, which stays where the choice cannot be changed; pressed, `line`, which shows on
/// the plate.
struct PolkaPlateStyle: ButtonStyle {
    let chosen: Bool
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            let shape = RoundedRectangle(cornerRadius: cornerRadius)
            let ink = state.enabled ? PolkaColor.ink : PolkaColor.nodata
            configuration.label
                .foregroundStyle(ink)
                .background(chosen ? PolkaColor.paper : state.pressed ? PolkaColor.line : Color.clear, in: shape)
                .overlay { shape.strokeBorder(chosen ? ink : Color.clear, lineWidth: PolkaMeasure.selectedBorder) }
                .contentShape(shape)
                .polkaFocusRing(state.focused, cornerRadius: cornerRadius)
        }
    }
}
