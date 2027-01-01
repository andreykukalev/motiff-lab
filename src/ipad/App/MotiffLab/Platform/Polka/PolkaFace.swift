import SwiftUI

// What a control lies on (kit rules, «Шесть правил вида», 2–5), the same in a bar, a panel, a window, a menu and the library: white with
// its shadow for what is pressed, `track` under the finger and under what is only read, `on` for what is on, open or chosen. No component
// and no screen picks these tones itself.

extension View {
    /// The ground of a control in `shape`: white with its shadow and a `line` round it; `track` while `pressed`; `on` with no line while it
    /// is on, open or chosen, and darker under the finger. `quiet`, it has no ground until it is pressed or on (an icon of the top bar, a row of a white sheet).
    func polkaFace(on: Bool = false, pressed: Bool = false, quiet: Bool = false, line: Color = PolkaColor.line, lineWidth: CGFloat = PolkaSize.lineWidth,
                   in shape: some InsettableShape) -> some View {
        background {
            if on || pressed {
                shape.fill(!on ? PolkaColor.track : pressed ? PolkaColor.statePlayPressed : PolkaColor.on)
            } else if !quiet {
                // The shadow is the ground's alone: laid on the whole control, its words would cast one too.
                shape.fill(PolkaColor.raised).polkaShadow(PolkaShadow.raised)
            }
        }
        .overlay { if !on, !quiet { shape.strokeBorder(line, lineWidth: lineWidth).allowsHitTesting(false) } }
    }

    /// What is only read, on a darker plate: an explanation, a file, a list of what is sent, a state.
    func polkaPlate() -> some View {
        padding(.horizontal, PolkaFormMeasure.inset)
            .padding(.vertical, PolkaSpace.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PolkaColor.track, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
    }

    /// Rows that are pressed, together on one white sheet; the caller divides them by `PolkaRule`.
    func polkaRaised() -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return clipShape(shape).polkaFace(in: shape)
    }
}

/// A button on `polkaFace`, its ground under the finger and its focus ring: what a button's label does not draw itself, for its own white
/// ground would hide the press.
struct PolkaFaceStyle: PolkaPressable {
    var on = false
    var quiet = false
    var cornerRadius = PolkaRadius.md

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
            .polkaFace(on: on, pressed: state.pressed, quiet: quiet, in: RoundedRectangle(cornerRadius: cornerRadius))
            .polkaFocusRing(state.focused, cornerRadius: cornerRadius)
    }
}
