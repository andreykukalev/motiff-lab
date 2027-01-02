import SwiftUI

/// The settings of a drawing tool in the pencil's panel (PolkaPencilTools; canvas PS-05, B-71…B-74), for the notes and a PDF's pages: the
/// colours and thicknesses of the pencil and the marker, the fill's colours and the taking of them off; the eraser has none. What they choose is the
/// stylus's too: one pen on the sheet.
struct PolkaPenSettings<Pen: PenHolder>: View {
    let text: UIText
    @ObservedObject var pen: Pen
    @Environment(\.polkaSwatchWidth) private var width

    var body: some View {
        let hand = pen.pen.inHand
        if hand == .fill {
            group(pen.pen.colours.filter { $0 != .noFill })
            PolkaPencilGap()
            takeOff
        } else if hand != .eraser {
            group(pen.pen.colours)
            PolkaPencilGap()
            group(PenState.widths)
        }
    }

    private var takeOff: some View {
        let chosen = pen.pen.has(.noFill)
        return Button { pen.pen.take(.noFill) } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.x, size: PolkaMeasure.iconSmall).accessibilityHidden(true)
                Text(text[StylusPalette.Choice.noFill.words]).polkaText(PolkaType.label).lineLimit(1)
            }
            .padding(.horizontal, PolkaSpace.lg).frame(minHeight: PolkaSize.control)
        }
        .buttonStyle(PolkaFaceStyle(on: chosen))
        .polkaSelected(chosen)
        .accessibilityIdentifier("ml-pencil-unfill")
    }

    private func group(_ choices: [StylusPalette.Choice]) -> some View {
        HStack(spacing: 0) {
            ForEach(choices, id: \.self) { choice in button(choice) }
        }
    }

    /// A colour or a thickness, on `on` while it is chosen.
    private func button(_ choice: StylusPalette.Choice) -> some View {
        let chosen = pen.pen.has(choice)
        return Button { pen.pen.take(choice) } label: {
            PolkaPenSample(choice: choice, size: PolkaStylusMeasure.swatchDot, tint: PolkaColor.ink, dots: PolkaPenSample.inPanel)
                .frame(width: width, height: PolkaMeasure.footToolHeight)
        }
        .buttonStyle(PolkaFaceStyle(on: chosen, quiet: true))
        .accessibilityLabel(text[choice.words])
        .polkaSelected(chosen)
    }
}

/// How wide a colour or a thickness of the panel is: the kit's touch, and as the canvas draws it only where the one row has no more room (ST-13).
private struct PolkaSwatchWidth: EnvironmentKey {
    static let defaultValue = PolkaSize.touchMin
}

extension EnvironmentValues {
    var polkaSwatchWidth: CGFloat {
        get { self[PolkaSwatchWidth.self] }
        set { self[PolkaSwatchWidth.self] = newValue }
    }
}
