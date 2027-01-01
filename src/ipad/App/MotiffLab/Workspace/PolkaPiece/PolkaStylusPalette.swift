import SwiftUI

/// The palette at the stylus' tip over the notes or a PDF's pages (kit rules, «Стилус без панелей»; canvas ST-05…ST-07, ST-14, ST-21): the outer arc of
/// buttons and the inner one of the colours or the thicknesses, on the side without the barrel and whole on the sheet (PaletteArc).
/// What it holds and does is StylusPalette's. It is a panel over the page, so it follows the theme.
struct PolkaStylusPalette<Pen: PenHolder>: View {
    let text: UIText
    @ObservedObject var palette: StylusPalette
    /// Observed for the tool in hand, its settings and whether there is a step to take back.
    @ObservedObject var pen: Pen
    /// The hand that writes, away from which it stands.
    let margin: StylusMargin
    /// The hand beside the stylus, whose touch as it rests closes nothing.
    let hand: StylusHand
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let tip = palette.open {
                    arcs(PaletteArc(tip: tip.at ?? CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2), barrel: tip.barrel,
                                    leftHand: margin.leftHand, in: proxy.size, most: palette.most))
                    // A touch on the panels closes it and does what it does there; one on the notes is the page's to tell (`takes`).
                    TouchesBegan { [palette, hand] point, _ in
                        if !hand.rests, !proxy.frame(in: .global).contains(point) { palette.close() }
                    }
                    .accessibilityHidden(true)
                }
            }
            .onChange(of: proxy.size) { palette.sheetChanged() }
        }
    }

    private func arcs(_ arc: PaletteArc) -> some View {
        let choices = palette.choices
        return ZStack {
            ZStack {
                PolkaPaletteBand(arc: arc, ring: .outer, count: palette.items.count, touched: { palette.touched() })
                if !choices.isEmpty { PolkaPaletteBand(arc: arc, ring: .inner, count: choices.count, touched: { palette.touched() }) }
            }
            .compositingGroup()
            .shadow(color: PolkaStylusMeasure.paletteShadow, radius: PolkaStylusMeasure.paletteShadowBlur / 2, y: PolkaStylusMeasure.paletteShadowDrop)
            ForEach(Array(palette.items.enumerated()), id: \.element) { index, item in
                button(item).position(arc.spot(index, of: palette.items.count, on: .outer))
            }
            ForEach(Array(choices.enumerated()), id: \.element) { index, choice in
                button(choice).position(arc.spot(index, of: choices.count, on: .inner))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.stylus.palette"])
        .accessibilityAction(.escape) { palette.close() }
        .accessibilityIdentifier("ml-stylus-palette")
    }

    private func button(_ item: StylusPalette.Item) -> some View {
        let chosen = palette.isChosen(item)
        return Button { palette.press(item) } label: {
            PolkaIcon(item.icon, size: PolkaStylusMeasure.paletteIcon)
                .frame(width: PolkaStylusMeasure.paletteOuterButton, height: PolkaStylusMeasure.paletteOuterButton)
                .overlay { if chosen { ring } }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaStylusMeasure.paletteOuterButton / 2))
        .accessibilityLabel(text[item.words])
        .polkaSelected(chosen)
        .polkaUnavailable(item == .back && !pen.canUndo ? text["polkaPiece.pencil.nothingToUndo"] : nil)
        .accessibilityIdentifier("ml-stylus-\(item.rawValue)")
    }

    private func button(_ choice: StylusPalette.Choice) -> some View {
        let chosen = palette.isChosen(choice)
        return Button { palette.press(choice) } label: {
            PolkaPenSample(choice: choice, size: PolkaStylusMeasure.paletteDot, tint: PolkaColor.ink)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                .overlay { if chosen { ring } }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
        .accessibilityLabel(text[choice.words])
        .polkaSelected(chosen)
    }

    private var ring: some View {
        Circle().strokeBorder(scheme == .dark ? PolkaColor.on : PolkaColor.edge, lineWidth: PolkaStylusMeasure.paletteRing)
    }
}

/// An arc's band under its buttons, `paper` in a `line` hairline; between two buttons it takes the touch, which is then nobody's.
private struct PolkaPaletteBand: View {
    let arc: PaletteArc
    let ring: PaletteArc.Ring
    let count: Int
    let touched: () -> Void

    var body: some View {
        let line = middle
        let band = line.strokedPath(StrokeStyle(lineWidth: ring.band, lineCap: .round))
        ZStack {
            line.stroke(PolkaColor.line, style: StrokeStyle(lineWidth: ring.band + 2 * PolkaSize.lineWidth, lineCap: .round))
            band.fill(PolkaColor.paper)
        }
        .contentShape(band)
        .onTapGesture(perform: touched)
        .accessibilityHidden(true)
    }

    private var middle: Path {
        let ends = arc.ends(of: count, on: ring)
        return Path { $0.addArc(center: arc.centre, radius: ring.radius, startAngle: .degrees(ends.first), endAngle: .degrees(ends.last), clockwise: false) }
    }
}

private extension StylusPalette.Item {
    /// The tool it takes; nil for what takes none.
    private var hand: PenState.Hand? { PenState.Hand(rawValue: rawValue) }
    var icon: PolkaIconName {
        switch self {
        case .place: .place
        case .note: .note
        default: hand?.icon ?? .undo
        }
    }
    var words: String { hand?.words ?? "polkaPiece.stylus.\(rawValue)" }
}
