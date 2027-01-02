import SwiftUI

/// A colour, the taking of a colour off, or a thickness as a button shows it, in the palette at the stylus' tip and in the pencil's row
/// (PolkaPenSettings): a dot of the colour as it looks on the page, which is white in both themes; none is an empty circle; a thickness
/// is a dot of its own size in the `tint`.
struct PolkaPenSample: View {
    let choice: StylusPalette.Choice
    let size: CGFloat
    let tint: Color
    /// The dot of each thickness, thin to thick.
    var dots = [PolkaStylusMeasure.paletteThin, PolkaStylusMeasure.paletteMiddle, PolkaStylusMeasure.paletteThick]
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        switch choice {
        case .ink(let ink): dot(InkPaint.pen(ink.rawValue), rim: scheme == .dark)
        case .marker(let ink): dot(InkPaint.marker(ink.rawValue), rim: true)
        case .fill(let ink): dot(ink.paint, rim: true)
        case .noFill: dot(nil, rim: true)
        case .width(let width): Circle().fill(tint).frame(width: dots[width], height: dots[width])
        }
    }

    /// The thicknesses in the panel.
    static let inPanel = [PolkaStylusMeasure.swatchThin, PolkaStylusMeasure.swatchMiddle, PolkaStylusMeasure.swatchThick]

    private func dot(_ colour: PolkaRGBA?, rim: Bool) -> some View {
        Circle().fill(colour.map(Color.init(polka:)) ?? Color.clear)
            .background(colour == nil ? Color.clear : PolkaColor.page, in: Circle())
            .overlay { if rim { Circle().strokeBorder(scheme == .dark ? PolkaColor.ink : PolkaColor.controlBorder, lineWidth: PolkaStylusMeasure.paletteRim) } }
            .frame(width: size, height: size)
    }
}

extension PenState.Hand {
    var icon: PolkaIconName {
        switch self {
        case .pencil: .pencil
        case .marker: .marker
        case .eraser: .eraser
        case .fill: .fill
        }
    }

    var words: String { self == .eraser ? "polkaPiece.stylus.rubber" : "polkaPiece.stylus.\(rawValue)" }
}

extension StylusPalette.Choice {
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

extension HighlightInk {
    /// The colour of a highlight by its name in the project file, an earlier app's carmine and ochre the pink and the yellow (score.css `.hl`).
    init?(kept colour: String) {
        self.init(rawValue: ["carmine": "pink", "ochre": "amber"][colour] ?? colour)
    }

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
