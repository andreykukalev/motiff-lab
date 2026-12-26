import SwiftUI

/// The scale of a view that fits its place by itself (kit rules, «Окно над нотами»; canvas IN-05 to IN-11): one group of
/// «−, the axis' sign, +» for each thing it scales, and «Авто» beside them. It knows no more than whether there is less or
/// more to show; the numbers stay with who draws the view (the falling notes' `fall-zoom.ts`).
struct PolkaZoomSteps: View {
    /// The axis: `vert` or `horiz`.
    let sign: PolkaIconName
    /// What it scales, for VoiceOver («Время»).
    let name: String
    let smaller: PolkaAction
    let larger: PolkaAction
    var canShrink = true
    var canGrow = true
    /// How much is in view, which VoiceOver reads with either button.
    var value = ""

    var body: some View {
        HStack(spacing: 0) {
            step(.minus, smaller, enabled: canShrink)
            PolkaIcon(sign).foregroundStyle(PolkaColor.textMuted)
            step(.plus, larger, enabled: canGrow)
        }
        .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }

    private func step(_ icon: PolkaIconName, _ action: PolkaAction, enabled: Bool) -> some View {
        Button(action: action.perform) {
            PolkaIcon(icon, size: PolkaMeasure.iconLarge)
                .frame(width: PolkaMeasure.zoomStep, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md, fill: PolkaColor.line))
        .buttonRepeatBehavior(.enabled)
        .disabled(!enabled)
        .help(action.title)
        .accessibilityLabel(action.title)
        .accessibilityValue(value)
    }
}

/// «Авто»: the view fits its place by itself, in an `ink` frame while it does (kit rules, «Окно над нотами»). Any − or +
/// switches it off, a touch of it brings it back.
struct PolkaAutoButton: View {
    let title: String
    /// What it does, for VoiceOver («Размер подбирает приложение»).
    let hint: String
    let isOn: Bool
    let turnOn: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        Button(action: turnOn) {
            Text(title).polkaText(PolkaType.label)
                .padding(.horizontal, PolkaSpace.lg)
                .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md, fill: PolkaColor.line))
        .background(isOn ? PolkaColor.paper : PolkaColor.surface2, in: shape)
        .overlay { shape.strokeBorder(isOn ? PolkaColor.ink : Color.clear, lineWidth: PolkaMeasure.selectedBorder) }
        .fixedSize()
        .accessibilityHint(hint)
        .polkaSelected(isOn)
    }
}
