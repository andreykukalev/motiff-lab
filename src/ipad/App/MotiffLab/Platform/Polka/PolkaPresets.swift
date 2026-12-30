import SwiftUI

/// Ready values in a row (kit «Скорость», canvas R-05: a recording's 50 … 110 %; IN-22: the tempo's 0.25× … 1.25×, each
/// `size.reach` high over the tempo it comes to, `size.preset-gap` apart): separate buttons 44 high on paper, each in
/// a `control-border` frame, their titles in `typography.preset`; the chosen one in an `ink` frame of `selected-border` on
/// `surface-3`, its title one face heavier (the token's «выбранное 700»), read by VoiceOver as selected. None is chosen
/// while the value is none of them (Andrei's answer 3 of 18.12: an own 69 % chooses no preset). The row is named for
/// VoiceOver («Скорость в процентах»). Where their words are wider than the row has room for (a large text) they stand in lines.
struct PolkaPresets<Value: Hashable>: View {
    let name: String
    let options: [PolkaOption<Value>]
    @Binding var selection: Value

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: gap) { buttons }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: 2), spacing: gap) { buttons }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }

    private var gap: CGFloat { detailed ? PolkaSize.presetGap : PolkaSpace.sm }
    private var detailed: Bool { options.contains { $0.detail != nil } }

    private var buttons: some View {
        ForEach(options) { option in
            let chosen = option.value == selection
            Button { selection = option.value } label: { words(option, chosen: chosen) }
                .buttonStyle(PolkaPresetStyle(chosen: chosen, cornerRadius: detailed ? PolkaRadius.lg : PolkaRadius.sm))
                .polkaSelected(chosen)
                .accessibilityLabel(option.spoken ?? option.title)
        }
    }

    private func words(_ option: PolkaOption<Value>, chosen: Bool) -> some View {
        VStack(spacing: PolkaTempoMeasure.captionGap) {
            let title = detailed ? PolkaType.tempo.sized(PolkaTempoMeasure.number) : chosen ? PolkaType.preset.bolder : PolkaType.preset
            Text(option.title).polkaText(title)
            if let detail = option.detail {
                Text(detail).polkaText(PolkaType.tempoShare).foregroundStyle(PolkaColor.textMuted)
            }
        }
        .monospacedDigit()
        .fixedSize()
        .frame(maxWidth: .infinity, minHeight: detailed ? PolkaSize.reach : PolkaSize.touchMin)
    }
}

/// One ready value's frame and fill in each state.
struct PolkaPresetStyle: PolkaPressable {
    let chosen: Bool
    var cornerRadius = PolkaRadius.sm

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        let fill = chosen ? PolkaColor.surface3 : state.pressed ? PolkaColor.surface2 : PolkaColor.paper
        return label
            .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
            .background(fill, in: shape)
            .overlay {
                shape.strokeBorder(chosen ? PolkaColor.ink : PolkaColor.controlBorder,
                                   lineWidth: chosen ? PolkaMeasure.selectedBorder : PolkaMeasure.controlBorderWidth)
            }
            .polkaFocusRing(state.focused, cornerRadius: cornerRadius)
    }
}
