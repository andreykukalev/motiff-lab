import SwiftUI

/// The palette at the stylus' tip over the notes (kit rules, «Стилус без панелей»; canvas ST-05…ST-07, ST-14, ST-21): the outer arc of
/// buttons and the inner one of the colours or the thicknesses, on the side without the barrel and whole on the sheet (PaletteArc).
/// What it holds and does is StylusPalette's. It is a panel over the page, so it follows the theme.
struct PolkaStylusPalette: View {
    let text: UIText
    let score: ScoreController
    @ObservedObject var palette: StylusPalette
    /// Observed for the tool in hand, its settings and whether there is a step to take back.
    @ObservedObject var pen: PenModel
    @Environment(\.colorScheme) private var scheme

    init(session: PolkaPieceSession) {
        text = session.text
        score = session.score
        palette = session.score.stylus.palette
        pen = session.score.penModel
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let tip = palette.open {
                    arcs(PaletteArc(tip: tip.at ?? CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2), barrel: tip.barrel,
                                    leftHand: score.stylus.margin.leftHand, in: proxy.size, most: StylusPalette.most))
                    // A touch on the panels closes it and does what it does there; one on the notes is the page's to tell (`takes`).
                    TouchesBegan { [palette, hand = score.stylus.hand] point, _ in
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
                PolkaPaletteBand(arc: arc, ring: .outer, count: StylusPalette.Item.allCases.count, touched: { palette.touched() })
                if !choices.isEmpty { PolkaPaletteBand(arc: arc, ring: .inner, count: choices.count, touched: { palette.touched() }) }
            }
            .compositingGroup()
            .shadow(color: PolkaStylusMeasure.paletteShadow, radius: PolkaStylusMeasure.paletteShadowBlur / 2, y: PolkaStylusMeasure.paletteShadowDrop)
            ForEach(Array(StylusPalette.Item.allCases.enumerated()), id: \.element) { index, item in
                button(item).position(arc.spot(index, of: StylusPalette.Item.allCases.count, on: .outer))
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
            sample(choice)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                .overlay { if chosen { ring } }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
        .accessibilityLabel(text[choice.words])
        .polkaSelected(chosen)
    }

    private var ring: some View {
        Circle().strokeBorder(scheme == .dark ? PolkaColor.brass : PolkaColor.edge, lineWidth: PolkaStylusMeasure.paletteRing)
    }

    @ViewBuilder private func sample(_ choice: StylusPalette.Choice) -> some View {
        switch choice {
        case .ink(let ink): dot(InkPaint.pen(ink.rawValue), rim: scheme == .dark)
        case .marker(let ink): dot(InkPaint.marker(ink.rawValue), rim: true)
        case .fill(let ink): dot(ink.paint, rim: true)
        case .noFill: dot(nil, rim: true)
        case .width(let width): Circle().fill(PolkaColor.ink).frame(width: Self.dots[width], height: Self.dots[width])
        }
    }

    /// The dot of each thickness, thin to thick.
    private static let dots = [PolkaStylusMeasure.paletteThin, PolkaStylusMeasure.paletteMiddle, PolkaStylusMeasure.paletteThick]

    /// A colour as it looks on the page, which is white in both themes; none is an empty circle.
    private func dot(_ colour: PolkaRGBA?, rim: Bool) -> some View {
        Circle().fill(colour.map(Color.init(polka:)) ?? Color.clear)
            .background(colour == nil ? Color.clear : PolkaColor.page, in: Circle())
            .overlay { if rim { Circle().strokeBorder(scheme == .dark ? PolkaColor.ink : PolkaColor.controlBorder, lineWidth: PolkaStylusMeasure.paletteRim) } }
            .frame(width: PolkaStylusMeasure.paletteDot, height: PolkaStylusMeasure.paletteDot)
    }
}

/// An arc's band under its buttons, `paper` in a `hair` line; between two buttons it takes the touch, which is then nobody's.
private struct PolkaPaletteBand: View {
    let arc: PaletteArc
    let ring: PaletteArc.Ring
    let count: Int
    let touched: () -> Void

    var body: some View {
        let line = middle
        let band = line.strokedPath(StrokeStyle(lineWidth: ring.band, lineCap: .round))
        ZStack {
            line.stroke(PolkaColor.hair, style: StrokeStyle(lineWidth: ring.band + 2 * PolkaSize.lineWidth, lineCap: .round))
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
    var icon: PolkaIconName {
        switch self {
        case .back: .undo
        case .pencil: .pencil
        case .marker: .marker
        case .eraser: .eraser
        case .fill: .fill
        }
    }

    var words: String { self == .eraser ? "polkaPiece.stylus.rubber" : "polkaPiece.stylus.\(rawValue)" }
}

private extension StylusPalette.Choice {
    var words: String {
        switch self {
        case .ink(let ink): "polkaPiece.stylus.ink.\(ink.rawValue)"
        case .marker(let ink): "polkaPiece.stylus.light.\(ink.rawValue)"
        case .fill(let ink): "polkaPiece.stylus.light.\(ink.rawValue)"
        case .noFill: "polkaPiece.stylus.light.none"
        case .width(let width): "polkaPiece.stylus.width.\(width)"
        }
    }
}

private extension HighlightInk {
    /// The kit's fill it lies in on the page (score.css `.hl`).
    var paint: PolkaRGBA {
        switch self {
        case .pink: PolkaFill.pink
        case .amber: PolkaFill.yellow
        case .forest: PolkaFill.green
        case .blue: PolkaFill.blue
        case .violet: PolkaFill.lilac
        }
    }
}
