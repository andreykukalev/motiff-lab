import SwiftUI

/// The row over the shelf in the map's place while a drawing tool of the pencil's capsule is on (canvas B-71…B-74, P-04), for the
/// notes and a PDF's pages: with the pencil and the marker their colours and thicknesses, on the notes with the choice of the two
/// first (`pair`; a PDF's capsule has both); with the eraser «Стереть все рисунки на странице…»; with the fill its colours and the
/// taking of it off. What it chooses is the stylus's too: one pen on the sheet. Narrow, the names give way, then it takes more lines.
struct PolkaPenRow<Pen: PenHolder>: View {
    let text: UIText
    @ObservedObject var pen: Pen
    let pair: Bool
    /// Asks whether every drawing on the page goes.
    let erase: () -> Void

    var body: some View {
        Group {
            switch pen.pen.inHand {
            case .pencil, .marker: writing
            case .eraser: rubbing
            case .fill: filling
            }
        }
        .padding(.horizontal, PolkaSpace.xl)
        .padding(.vertical, PolkaSpace.xs)
        .frame(maxWidth: .infinity, minHeight: PolkaStylusMeasure.rowHeight, alignment: .leading)
        .background(PolkaColor.paper)
        .overlay(alignment: .top) { Rectangle().fill(PolkaColor.hair).frame(height: PolkaSize.lineWidth) }
        .polkaCatches(overNotes: true)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text[pen.pen.inHand.words])
        .accessibilityIdentifier("ml-pen-row")
    }

    private var writing: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaStylusMeasure.rowGap) { writingGroups(named: true) }
            HStack(spacing: PolkaStylusMeasure.rowGap) { writingGroups(named: false) }
            PolkaFlow(spacing: PolkaStylusMeasure.rowGap, lineSpacing: PolkaSpace.xs) { writingGroups(named: false) }
        }
    }

    @ViewBuilder private func writingGroups(named: Bool) -> some View {
        if pair {
            HStack(spacing: PolkaSpace.sm) {
                tool(.pencil, named: named)
                tool(.marker, named: named)
            }
            divider
        }
        group(pen.pen.colours)
        divider
        group(PenState.widths)
    }

    private var rubbing: some View {
        Button(action: erase) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.trash, size: PolkaMeasure.iconMedium).accessibilityHidden(true)
                Text(text["polkaPiece.pencil.erasePage"]).multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.polka(.danger))
        .accessibilityIdentifier("ml-pencil-erase-page")
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var filling: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaStylusMeasure.rowGap) {
                colours
                divider
                lead.frame(maxWidth: PolkaStylusMeasure.rowWords, alignment: .leading)
                Spacer(minLength: 0)
                takeOff
            }
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                PolkaFlow(spacing: PolkaStylusMeasure.rowGap, lineSpacing: PolkaSpace.xs) {
                    colours
                    takeOff
                }
                lead
            }
        }
    }

    private var colours: some View { group(pen.pen.colours.filter { $0 != .noFill }) }

    /// How it is done: by a finger, or by the stylus alone where the iPad lets nothing else draw.
    private var lead: some View {
        let does = pen.pen.filling == .clear ? "unfill" : "fill", by = InkInput.stylusPreferred ? "stylus" : "finger"
        return Text(text["polkaPiece.pencil.\(does).\(by)"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true)
    }

    private var takeOff: some View {
        let chosen = pen.pen.has(.noFill)
        return Button(text[StylusPalette.Choice.noFill.words]) { pen.pen.take(.noFill) }
            .buttonStyle(.polka(.normal))
            .overlay { if chosen { RoundedRectangle(cornerRadius: PolkaRadius.md).strokeBorder(PolkaColor.ink, lineWidth: PolkaStylusMeasure.rowToolBorder) } }
            .polkaSelected(chosen)
            .accessibilityIdentifier("ml-pencil-unfill")
    }

    // MARK: - Its parts

    /// «Карандаш» or «Маркер».
    private func tool(_ hand: PenState.Hand, named: Bool) -> some View {
        let chosen = pen.pen.inHand == hand
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return Button { pen.pen.take(hand) } label: {
            HStack(spacing: PolkaStylusMeasure.rowToolGap) {
                PolkaIcon(hand.icon, size: PolkaMeasure.iconMedium).accessibilityHidden(true)
                if named { Text(text[hand.words]).polkaText(PolkaType.label).lineLimit(1).fixedSize() }
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.md)
            .frame(minWidth: named ? PolkaStylusMeasure.rowToolWidth : PolkaSize.control, minHeight: PolkaSize.control)
            .overlay {
                shape.strokeBorder(chosen ? PolkaColor.ink : PolkaColor.controlBorder,
                                   lineWidth: chosen ? PolkaStylusMeasure.rowToolBorder : PolkaMeasure.controlBorderWidth)
            }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(text[hand.words])
        .polkaSelected(chosen)
        .accessibilityIdentifier("ml-pen-\(hand.rawValue)")
    }

    private func group(_ choices: [StylusPalette.Choice]) -> some View {
        HStack(spacing: PolkaSpace.xxs) {
            ForEach(choices, id: \.self) { choice in button(choice) }
        }
    }

    /// A colour, ringed while it is chosen, or a thickness, framed.
    private func button(_ choice: StylusPalette.Choice) -> some View {
        let chosen = pen.pen.has(choice)
        let shape = RoundedRectangle(cornerRadius: isWidth(choice) ? PolkaRadius.sm : PolkaSize.touchMin / 2)
        return Button { pen.pen.take(choice) } label: {
            PolkaPenSample(choice: choice, size: PolkaStylusMeasure.rowDot, tint: tint)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                .overlay {
                    if chosen { shape.strokeBorder(PolkaColor.ink, lineWidth: isWidth(choice) ? PolkaStylusMeasure.rowToolBorder : PolkaStylusMeasure.rowRing) }
                }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
        .accessibilityLabel(text[choice.words])
        .polkaSelected(chosen)
    }

    /// The thicknesses are dots of the tool's colour, graphite as the theme's ink.
    private var tint: Color {
        switch pen.pen.inHand {
        case .pencil where pen.pen.pencil.ink != .graphite: Color(polka: InkPaint.pen(pen.pen.pencil.ink.rawValue))
        case .marker: Color(polka: InkPaint.marker(pen.pen.marker.ink.rawValue))
        default: PolkaColor.ink
        }
    }

    private func isWidth(_ choice: StylusPalette.Choice) -> Bool {
        if case .width = choice { true } else { false }
    }

    private var divider: some View {
        Rectangle().fill(PolkaColor.hair).frame(width: PolkaSize.lineWidth, height: PolkaStylusMeasure.rowDivider).accessibilityHidden(true)
    }
}
