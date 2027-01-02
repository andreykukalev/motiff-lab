import SwiftUI

/// The grip at the end of a row that is put in another order (canvas TL-01, SP-01; kit `size.tool-grip`): dragged, the row goes with the
/// finger, at once and never as a scroll of the list (`PolkaRowDrag`). `up` and `down` are VoiceOver's actions, and the arrows a keyboard's.
struct PolkaRowGrip: View {
    /// The kit's icon it is drawn as (the dots of a row of the stack); nil: the two lines of a card of «Инструменты».
    var icon: PolkaIconName?
    /// What it moves, for VoiceOver.
    let label: String
    let up: String
    let down: String
    /// It stands on the amber of a card that acts.
    var onAmber = false
    let canRise: Bool
    let canSink: Bool
    /// One place up (-1) or down (+1).
    let step: (Int) -> Void
    let drag: (PolkaGripTouch.Phase, CGFloat) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        sign
            .foregroundStyle(onAmber ? PolkaColor.ink : icon == nil ? PolkaColor.textMuted : PolkaColor.controlBorder)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .focusable()
            .focused($focused)
            .polkaFocusRing(focused, cornerRadius: PolkaRadius.md)
            // The row cuts off what goes past its edge, the ring too.
            .padding(PolkaSpace.xs)
            .overlay { PolkaGripTouch { drag($0, $1.y) } }
            .onKeyPress(.upArrow) { pressed(-1) }
            .onKeyPress(.downArrow) { pressed(1) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityActions {
                if canRise { Button(up) { step(-1) } }
                if canSink { Button(down) { step(1) } }
            }
    }

    @ViewBuilder private var sign: some View {
        if let icon {
            PolkaIcon(icon, size: PolkaMeasure.iconMedium)
        } else {
            PolkaSign(.grip, size: CGSize(width: PolkaMeasure.iconLarge, height: PolkaMeasure.iconLarge))
        }
    }

    private func pressed(_ by: Int) -> KeyPress.Result {
        step(by)
        return .handled
    }
}
