import SwiftUI

/// Segments (kit rules, «Компоненты и состояния»; `size.segment-group`, `size.segment`): a group in a `control-border`
/// frame, 52 high, on `paper`, of segments 44 high in the `label` style; the chosen one white in an `ink` outline of
/// `selected-border` («Весь холст в виде «Лист на пюпитре»», 21.12: «выбранный сегмент белый с чернильным контуром»; no
/// dark fill, whatever the canvas still draws on B-96, B-102, B-147) and read by VoiceOver as selected. The group is
/// named for VoiceOver («Какая рука звучит»).
/// In a window, the settings and the library (instruction of 29 December, part 4, «Переключатель»; canvas B-119): a `track`
/// with no frame, the chosen one on a white raised plate with no outline, the others in the middle weight; a long title takes
/// a second line, one that cannot be chosen yet (`waits`) is pale and a touch tells why, and in the largest texts the segments stand one under another.
struct PolkaSegments<Value: Hashable>: View {
    let name: String
    let options: [PolkaOption<Value>]
    /// The least height of a segment.
    var height = PolkaSize.segment
    @Binding var selection: Value
    @Environment(\.polkaWindowTones) private var window
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: window ? PolkaFormMeasure.trackRadius : PolkaRadius.md)
        let stacked = window && typeSize.isAccessibilitySize
        let row = stacked ? AnyLayout(VStackLayout(spacing: PolkaSpace.xxs))
            : AnyLayout(PolkaSegmentsRow(spacing: PolkaSpace.xxs))
        row {
            ForEach(options) { option in
                let chosen = option.value == selection
                Button { selection = option.value } label: {
                    let title = self.title(option.title, chosen: chosen, waits: option.waits != nil)
                    // The room beside the title gives way before the title does: seven steps of «Скорость» share a
                    // popover's width, and «100» was cut to «…» between its sides (screens of 16 December).
                    ViewThatFits(in: .horizontal) {
                        title.padding(.horizontal, PolkaSpace.md)
                        title
                    }
                    // As high as the row, which a title on two lines makes higher; one under another each keeps its own.
                    .frame(maxWidth: .infinity, minHeight: height, maxHeight: stacked ? nil : .infinity)
                }
                .buttonStyle(PolkaSegmentStyle(chosen: chosen, waits: option.waits != nil))
                .polkaUnavailable(telling: option.waits)
                .polkaSelected(chosen)
                .accessibilityLabel(option.spoken ?? option.title)
            }
        }
        .padding(window ? PolkaFormMeasure.trackInset : PolkaSpace.xs)
        .frame(minHeight: window ? nil : PolkaSize.segmentGroup)
        .background(window ? PolkaColor.track : PolkaColor.paper, in: shape)
        .overlay { if !window { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }

    /// A segment's words. In a window one not chosen is lighter and keeps the room of its chosen weight, so that no segment
    /// moves as the choice does.
    private func title(_ words: String, chosen: Bool, waits: Bool) -> some View {
        Text(words).polkaText(PolkaType.label)
            .opacity(window && !chosen ? 0 : 1)
            .overlay { if window && !chosen { Text(words).polkaText(waits ? PolkaType.label.regular : PolkaType.label.medium) } }
            .multilineTextAlignment(.center)
            .lineLimit(window ? 2 : 1)
    }
}

/// Segments side by side, each as wide as its words with the kit's room beside them and the room left shared equally;
/// short of room, each gives up the same share of its own, and a title gives up its side room before its words
/// (`PolkaSegments`). As wide as it is offered, as `PolkaSegments` always was. Equal widths left «Две рядом» touching its
/// sides beside «Целиком» (S11 of the 1.22 screen check).
struct PolkaSegmentsRow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let wanted = sizes.map(\.width).reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0))
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? wanted
        // A title that takes a second line in its share of a short room makes the row higher.
        let widths = Self.widths(sizes.map(\.width), spacing: spacing, room: width)
        let heights = zip(subviews, widths).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }
        return CGSize(width: width, height: heights.max() ?? 0)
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
struct PolkaSegmentStyle: PolkaPressable {
    let chosen: Bool
    var waits = false

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        Self.look(chosen: chosen, waits: waits, state: state) { label }
    }

    static func look<Label: View>(chosen: Bool, waits: Bool = false, state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.sm)
        let outlined = chosen && !state.window
        return label()
            .foregroundStyle(waits ? PolkaColor.textMuted : !state.enabled ? PolkaColor.nodata : state.window && !chosen ? PolkaColor.text2 : PolkaColor.ink)
            .background {
                if chosen && state.window {
                    shape.fill(PolkaColor.raised).polkaShadow(PolkaShadow.pill)
                } else {
                    shape.fill(chosen ? PolkaColor.paper : !state.pressed ? Color.clear : state.window ? PolkaColor.line : PolkaColor.surface2)
                }
            }
            .overlay { shape.strokeBorder(outlined ? PolkaColor.ink : Color.clear, lineWidth: PolkaMeasure.selectedBorder) }
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.sm)
    }
}

/// One of a few side by side on a plate of `surface-2` (PS-01's three hands, PS-12's «PDF | Ноты»), as large as its label:
/// chosen, on `paper` in an `ink` frame, which stays where the choice cannot be changed; pressed, `line`, which shows on
/// the plate.
struct PolkaPlateStyle: PolkaPressable {
    let chosen: Bool
    let cornerRadius: CGFloat

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        let ink = state.enabled ? PolkaColor.ink : PolkaColor.nodata
        return label
            .foregroundStyle(ink)
            .background(chosen ? PolkaColor.paper : state.pressed ? PolkaColor.line : Color.clear, in: shape)
            .overlay { shape.strokeBorder(chosen ? ink : Color.clear, lineWidth: PolkaMeasure.selectedBorder) }
            .polkaFocusRing(state.focused, cornerRadius: cornerRadius)
    }
}
