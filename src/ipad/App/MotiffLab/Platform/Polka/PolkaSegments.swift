import SwiftUI

/// Segments (kit rules, «Переключатель из нескольких»; canvas EV-01, B-119): a `track` with no frame, `segment` high and 3 round them, the
/// chosen one on a white raised plate with no outline and read by VoiceOver as selected, the others in the middle weight; a long title
/// takes a second line, one that cannot be chosen yet (`waits`) is pale and a touch tells why, and in the largest texts the segments
/// stand one under another. The group is named for VoiceOver («Какая рука звучит»).
struct PolkaSegments<Value: Hashable>: View {
    let name: String
    let options: [PolkaOption<Value>]
    /// The least height of a segment.
    var height = PolkaSize.segment
    @Binding var selection: Value
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        let stacked = typeSize.isAccessibilitySize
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
        .padding(PolkaFormMeasure.trackInset)
        .background(PolkaColor.track, in: shape)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }

    /// A segment's words. One not chosen is lighter and keeps the room of its chosen weight, so that no segment
    /// moves as the choice does.
    private func title(_ words: String, chosen: Bool, waits: Bool) -> some View {
        Text(words).polkaText(PolkaType.label)
            .opacity(chosen ? 1 : 0)
            .overlay { if !chosen { Text(words).polkaText(waits ? PolkaType.label.regular : PolkaType.label.medium) } }
            .multilineTextAlignment(.center)
            .lineLimit(2)
    }
}

/// Segments side by side, all of one width (canvas B-04, B-24) where each holds its words with the kit's room beside them; else each as wide as those
/// and the room left shared equally; short of room, each gives up the same share of its own, and a title gives up its side room before its words
/// (`PolkaSegments`). As wide as it is offered, as `PolkaSegments` always was. Equal widths in a narrow row left «Две рядом» touching its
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

    /// Each segment's width in `room` (its whole width, spaces between included): an equal share where none is wider, its own and an equal share of what is
    /// left, or its own less the same share of it when they do not fit.
    static func widths(_ own: [CGFloat], spacing: CGFloat, room: CGFloat) -> [CGFloat] {
        guard !own.isEmpty else { return own }
        let free = room - spacing * CGFloat(own.count - 1)
        let wanted = own.reduce(0, +)
        guard wanted > 0 else { return own.map { _ in max(free, 0) / CGFloat(own.count) } }
        let share = free / CGFloat(own.count)
        if own.allSatisfy({ $0 <= share }) { return own.map { _ in share } }
        if free >= wanted { return own.map { $0 + (free - wanted) / CGFloat(own.count) } }
        return own.map { $0 * max(free, 0) / wanted }
    }
}

/// One segment on its `track`, as large as its label: chosen, on a white raised plate; pressed, on `line`, which shows on the track. Every
/// switch of a few takes it, the shelf's hands and «PDF | Ноты» too.
struct PolkaSegmentStyle: PolkaPressable {
    let chosen: Bool
    var waits = false
    var cornerRadius = PolkaRadius.sm
    /// Between the plate and the track's edge where the target takes the track's whole height.
    var inset: CGFloat = 0

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        return label
            .foregroundStyle(waits ? PolkaColor.textMuted : !state.enabled ? PolkaColor.nodata : chosen ? PolkaColor.ink : PolkaColor.text2)
            .background {
                if chosen {
                    shape.fill(PolkaColor.raised).polkaShadow(PolkaShadow.raised).padding(inset)
                } else if state.pressed {
                    shape.fill(PolkaColor.line).padding(inset)
                }
            }
            .polkaFocusRing(state.focused, cornerRadius: cornerRadius)
    }
}
