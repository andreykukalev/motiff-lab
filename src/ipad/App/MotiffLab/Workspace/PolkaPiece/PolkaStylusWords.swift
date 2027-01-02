import SwiftUI

/// «Проведите по нотам» over the sheet while the palette's fill or a new place waits for its one movement, with × that calls it off (canvas ST-10);
/// the panel's fill goes on, and its button shows it.
struct PolkaStylusWords<Pen: PenHolder>: View {
    let text: UIText
    @ObservedObject var pen: Pen

    var body: some View {
        ZStack {
            if pen.penOn, placing || !pen.pen.fillLasts && pen.pen.filling != nil {
                lead.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .polkaOnPage()
    }

    private var placing: Bool { pen.pen.placing }

    private var lead: some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(text["polkaPiece.stylus.lead"]).polkaText(PolkaType.tempoShare.sized(PolkaType.answerLead.size)).foregroundStyle(PolkaColor.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { if placing { pen.pen.endPlacing() } else { pen.pen.endFill() } } label: {
                PolkaIcon(.x, size: PolkaMeasure.iconMedium).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
            .accessibilityLabel(text[placing ? "polkaPiece.stylus.place.close" : "polkaPiece.stylus.lead.close"])
            .accessibilityIdentifier("ml-stylus-lead-close")
        }
        .padding(.leading, PolkaStylusMeasure.pillLeading)
        .padding(.trailing, PolkaStylusMeasure.pillTrailing)
        .frame(minHeight: PolkaStylusMeasure.pillHeight)
        .frame(maxWidth: PolkaStylusMeasure.pillWidth)
        .fixedSize(horizontal: false, vertical: true)
        .polkaStylusPlate(PolkaColor.paper, RoundedRectangle(cornerRadius: PolkaStylusMeasure.pillHeight / 2), blur: PolkaStylusMeasure.pillShadowBlur, drop: PolkaStylusMeasure.pillShadowDrop)
        .padding(.bottom, PolkaStylusMeasure.pillBottom)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-stylus-lead")
    }
}

extension View {
    /// The ground of a word for the stylus over the page, with its own shadow.
    func polkaStylusPlate(_ colour: Color, _ shape: RoundedRectangle, blur: CGFloat, drop: CGFloat) -> some View {
        background {
            shape.fill(colour)
                .shadow(color: PolkaStylusMeasure.pillShadow, radius: blur / 2, y: drop)
                .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
        }
    }
}
