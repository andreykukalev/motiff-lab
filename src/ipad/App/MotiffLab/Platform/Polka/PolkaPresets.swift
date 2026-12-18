import SwiftUI

/// Ready values in a row (kit «Скорость», canvas R-05: the speed's 50 … 110 %): separate buttons 44 high on paper, each in
/// a `control-border` frame, their titles in `typography.preset`; the chosen one in an `ink` frame of `selected-border` on
/// `surface-3`, its title one face heavier (the token's «выбранное 700»), read by VoiceOver as selected. None is chosen
/// while the value is none of them (Andrei's answer 3 of 18.12: an own 69 % chooses no preset). The row is named for
/// VoiceOver («Скорость в процентах»).
struct PolkaPresets<Value: Hashable>: View {
    let name: String
    let options: [PolkaOption<Value>]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            ForEach(options) { option in
                let chosen = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.title).polkaText(chosen ? PolkaType.preset.bolder : PolkaType.preset).lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPresetStyle(chosen: chosen))
                .polkaSelected(chosen)
                .accessibilityLabel(option.spoken ?? option.title)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }
}

/// One ready value's frame and fill in each state.
struct PolkaPresetStyle: ButtonStyle {
    let chosen: Bool

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.sm)
            let fill = chosen ? PolkaColor.surface3 : state.pressed ? PolkaColor.surface2 : PolkaColor.paper
            configuration.label
                .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
                .background(fill, in: shape)
                .overlay {
                    shape.strokeBorder(chosen ? PolkaColor.ink : PolkaColor.controlBorder,
                                       lineWidth: chosen ? PolkaMeasure.selectedBorder : PolkaMeasure.controlBorderWidth)
                }
                .contentShape(shape)
                .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.sm)
        }
    }
}
