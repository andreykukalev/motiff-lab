import SwiftUI

/// What the stylus is told in words over its sheet: «Проведите по нотам» while the fill or a new place waits for its
/// movement, with × that calls it off (canvas ST-10), though not a fill of the pencil's capsule, whose row has both, and the hint of the very first stroke beside the margin's «назад» (ST-17).
struct PolkaStylusWords<Pen: PenHolder>: View {
    let text: UIText
    @ObservedObject var pen: Pen
    @ObservedObject var hint: StylusHint
    @ObservedObject var margin: StylusMargin

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if pen.penOn, placing || !pen.fingerOn && pen.pen.filling != nil {
                    lead.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
                if let way = hint.shows, let across = margin.beside {
                    told(text["polkaPiece.stylus.hint.\(way.rawValue)"])
                        .padding(margin.onRight ? .trailing : .leading, PolkaStylusMeasure.hintEdge)
                        .frame(maxWidth: .infinity, alignment: margin.onRight ? .trailing : .leading)
                        .position(x: proxy.size.width / 2, y: across)
                }
            }
        }
        .onChange(of: hint.shows) { _, way in
            if let way { AccessibilityNotification.Announcement(text["polkaPiece.stylus.hint.\(way.rawValue)"]).post() }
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
        .background { ground(RoundedRectangle(cornerRadius: PolkaStylusMeasure.pillHeight / 2), blur: PolkaStylusMeasure.pillShadowBlur, drop: PolkaStylusMeasure.pillShadowDrop) }
        .padding(.bottom, PolkaStylusMeasure.pillBottom)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-stylus-lead")
    }

    private func told(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.tempoShare).foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaStylusMeasure.hintSide)
            .padding(.vertical, PolkaStylusMeasure.hintRise)
            .background { ground(RoundedRectangle(cornerRadius: PolkaRadius.md), blur: PolkaStylusMeasure.paletteShadowBlur, drop: PolkaStylusMeasure.hintShadowDrop) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func ground(_ shape: RoundedRectangle, blur: CGFloat, drop: CGFloat) -> some View {
        shape.fill(PolkaColor.paper)
            .shadow(color: PolkaStylusMeasure.pillShadow, radius: blur / 2, y: drop)
            .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
    }
}
