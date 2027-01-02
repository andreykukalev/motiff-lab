import SwiftUI

// What a tool in hand shows at a piece screen's foot: the buttons of its panel (PolkaFootPanel) and its round sign.

/// A button of the panel at the foot: its sign over its word, 60 high (canvas PS-05, ST-13), white while it is `chosen`, as the canvas draws it.
struct PolkaFootTool: View {
    let icon: PolkaIconName
    let title: String
    /// What VoiceOver says of it where that is more than its word.
    var spoken: String?
    /// Whether it is the tool in hand; nil: it is no tool to choose («Меню»).
    var chosen: Bool?
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        let on = chosen == true
        Button(action: action) {
            VStack(spacing: PolkaSpace.xs) {
                PolkaIcon(icon, size: PolkaMeasure.footToolIcon)
                Text(title).polkaText(on ? PolkaType.shelfLabel : PolkaType.tempoShare.sized(PolkaType.shelfLabel.size)).lineLimit(1)
            }
            .padding(.horizontal, PolkaMeasure.footPanelEnds)
            .frame(minWidth: PolkaMeasure.footToolWidth, minHeight: PolkaMeasure.footToolHeight)
            .contentShape(shape)
        }
        .buttonStyle(PolkaFootToolStyle(chosen: on))
        .accessibilityLabel(spoken ?? title)
        .polkaSelected(on)
    }
}

/// What is chosen in the panel stands on white with neither line nor shadow (canvas B-17, B-71…B-74): a tool, a colour, a thickness, a finger.
struct PolkaFootToolStyle: PolkaPressable {
    let chosen: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
            .background { if chosen || state.pressed { RoundedRectangle(cornerRadius: PolkaRadius.md).fill(state.pressed ? PolkaColor.track : PolkaColor.raised) } }
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}

/// A round control on its own `surface`, which takes the tone `pressed` under the finger.
private struct PolkaFootRoundStyle: PolkaPressable {
    let surface: PolkaSurface
    let pressed: Color
    let size: CGFloat

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
            .polkaSurface(state.pressed ? surface.toned(pressed) : surface, in: Circle())
            .polkaFocusRing(state.focused, cornerRadius: size / 2)
    }
}

/// The round sign of the pencil while it is on (kit rules, «Знак карандаша (ST-02)»): `on` in a ring of `edge`, with the dot of the colour in hand at
/// its foot; the eraser's has its own sign and no dot. A touch opens the tool's panel.
struct PolkaFootSign: View {
    let icon: PolkaIconName
    var colour: Color?
    let title: String
    /// Its panel is open.
    let open: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PolkaIcon(icon, size: PolkaMeasure.footSignIcon)
                .frame(width: PolkaSize.penSign, height: PolkaSize.penSign)
                .overlay { Circle().inset(by: -PolkaMeasure.footSignRing).strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.footSignRing) }
                .overlay(alignment: .bottomTrailing) { if let colour { dot(colour) } }
                .contentShape(Circle())
        }
        .buttonStyle(PolkaFootRoundStyle(surface: .sign, pressed: PolkaColor.statePlayPressed, size: PolkaSize.penSign))
        .accessibilityLabel(title)
        .polkaSelected(open)
    }

    private func dot(_ colour: Color) -> some View {
        Circle().fill(colour)
            .overlay { Circle().strokeBorder(PolkaColor.page, lineWidth: PolkaMeasure.footSignRim) }
            .frame(width: PolkaMeasure.footSignDot, height: PolkaMeasure.footSignDot)
            .padding(PolkaMeasure.footSignDotInset)
    }
}

/// «Назад» or «вперёд» over the pencil's sign (kit rules, «Знак карандаша (ST-02)»): a circle of `paper` with the shadow.
struct PolkaFootStep: View {
    let icon: PolkaIconName
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PolkaIcon(icon, size: PolkaMeasure.iconLarge)
                .frame(width: PolkaSize.penUndo, height: PolkaSize.penUndo)
                .contentShape(Circle())
        }
        .buttonStyle(PolkaFootRoundStyle(surface: .step, pressed: PolkaColor.track, size: PolkaSize.penUndo))
        .accessibilityLabel(title)
    }
}
