import SwiftUI

/// A button of the recording's bar (kit rules, «Запись: подбор на слух», «Нижняя панель»): `record-button` high, or as `height` says, on its own soft ground,
/// `lit`, filled `on`, while what it turns on is on, which VoiceOver hears unless its name says it already (`saysLit`).
struct PolkaRecordingButton<Label: View>: View {
    let title: String
    let width: CGFloat
    /// How narrow it goes where the bar has not the room; nil: always `width`.
    var least: CGFloat?
    var height = PolkaRecordMeasure.button
    var lit = false
    var saysLit = true
    var unavailable: String?
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.sm) { label }
                .polkaText(PolkaType.label.sized(PolkaRecordMeasure.word))
                .monospacedDigit()
                .lineLimit(1)
                // A bar's button keeps its size.
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .buttonStyle(PolkaRecordingButtonStyle(width: width, least: least, height: height, lit: lit))
        .polkaUnavailable(unavailable)
        .accessibilityLabel(title)
        .polkaSelected(lit && saysLit)
        .help(title)
    }
}

struct PolkaRecordingButtonStyle: PolkaPressable {
    let width: CGFloat
    let least: CGFloat?
    let height: CGFloat
    let lit: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        let on = lit && state.enabled
        return label
            .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
            .frame(minWidth: least ?? width, idealWidth: width, maxWidth: width)
            .frame(height: height)
            .polkaFace(on: on, pressed: state.pressed, in: shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}
