import SwiftUI

/// The shelf's button back to the place left (kit rules, «Кнопка возврата (NE-06)»; canvas NE-05…NE-09, NE-27…NE-29): the undo arrow and the
/// place's name in the musician's hand or its bars in print, on `paper` in a `control-border` frame. One size whatever it says: a
/// longer name is drawn smaller, then cut, and VoiceOver has it whole (`title`).
struct PolkaShelfBackButton: View {
    let name: String
    /// The musician's own word for it.
    let own: Bool
    let title: String
    var unavailable: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.xs) {
                PolkaIcon(.undo, size: PolkaMeasure.iconSmall)
                Text(name)
                    .polkaText(own ? PolkaType.handMark.sized(PolkaShelfMeasure.backHand) : PolkaType.label.sized(PolkaShelfMeasure.backBars))
                    .foregroundStyle(own ? PolkaColor.pencil : PolkaColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(PolkaBar.leastScale)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .padding(.horizontal, PolkaSpace.xs)
        }
        .buttonStyle(PolkaShelfBackStyle())
        .polkaUnavailable(unavailable)
        .help(title)
        .accessibilityLabel(title)
    }
}

private struct PolkaShelfBackStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
            configuration.label
                .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
                .frame(width: PolkaShelfMeasure.back, height: PolkaSize.reach)
                .background(state.pressed ? PolkaColor.surface2 : PolkaColor.paper, in: shape)
                .overlay { shape.strokeBorder(state.enabled ? PolkaColor.controlBorder : PolkaColor.hair, lineWidth: PolkaMeasure.controlBorderWidth) }
                .contentShape(shape)
                .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.xl)
        }
    }
}
