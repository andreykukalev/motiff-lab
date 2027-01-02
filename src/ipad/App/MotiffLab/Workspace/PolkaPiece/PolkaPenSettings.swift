import SwiftUI

/// The settings of a drawing tool in the pencil's panel (PolkaPencilTools; canvas PS-05, B-17, B-71…B-74), for the notes and a PDF's pages: the
/// colours and thicknesses of the pencil and the marker, the fill's colours and the taking of them off; the eraser has none. Beside «Фраза» stand the pencil's. What they choose is the
/// stylus's too: one pen on the sheet.
struct PolkaPenSettings<Pen: PenHolder>: View {
    let text: UIText
    @ObservedObject var pen: Pen
    /// Whose settings, where that is not the pen's own tool in hand.
    var of: PenState.Hand?

    var body: some View {
        let hand = of ?? pen.pen.inHand
        if hand == .fill {
            group(PenState.colours(of: hand).filter { $0 != .noFill })
            PolkaPencilGap()
            takeOff
        } else if hand != .eraser {
            group(PenState.colours(of: hand))
            PolkaPencilGap()
            group(PenState.widths)
        }
    }

    private var takeOff: some View {
        Button { pen.pen.take(.noFill) } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.x, size: PolkaMeasure.iconSmall).accessibilityHidden(true)
                Text(text[StylusPalette.Choice.noFill.words]).lineLimit(1)
            }
        }
        .buttonStyle(.polka(.normal))
        .polkaSelected(pen.pen.has(.noFill))
        .accessibilityIdentifier("ml-pencil-unfill")
    }

    private func group(_ choices: [StylusPalette.Choice]) -> some View {
        HStack(spacing: 0) {
            ForEach(choices, id: \.self) { choice in button(choice) }
        }
    }

    /// A colour or a thickness, on white while it is chosen.
    private func button(_ choice: StylusPalette.Choice) -> some View {
        let chosen = pen.pen.has(choice, of: of)
        return Button { pen.pen.take(choice, of: of) } label: {
            PolkaPenSample(choice: choice, size: PolkaStylusMeasure.swatchDot, tint: PolkaColor.ink, dots: PolkaPenSample.inPanel)
                .frame(width: PolkaStylusMeasure.swatchWidth, height: PolkaMeasure.footToolHeight)
        }
        .buttonStyle(PolkaFootToolStyle(chosen: chosen))
        .accessibilityLabel(text[choice.words])
        .polkaSelected(chosen)
    }
}
