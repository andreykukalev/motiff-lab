import SwiftUI

/// «Стр. | Фразы» at the left end of the piece's thin line (kit rules, «Стр. | Фразы»; canvas IN-19…IN-21): what the shelf's arrows step by
/// (PolkaPieceLeafing). It is drawn on the line and touched a little over it too; there is none without own phrases.
struct PolkaPieceLeafToggle: View {
    @ObservedObject var leafing: PolkaPieceLeafing
    let text: UIText

    /// Where the line starts beside it.
    static let room = PolkaSize.lineToggleLeft + PolkaSize.lineTogglePages + PolkaSize.lineTogglePhrases + PolkaSpace.xl

    var body: some View {
        if leafing.choosable {
            HStack(spacing: 0) {
                segment(.pages, text["polkaPiece.leaf.pages"], spoken: text["polkaPiece.leaf.pages.spoken"], width: PolkaSize.lineTogglePages)
                segment(.phrases, text["polkaPiece.phrases"], spoken: text["polkaPiece.leaf.phrases.spoken"], width: PolkaSize.lineTogglePhrases)
            }
            .background(alignment: .bottom) {
                RoundedRectangle(cornerRadius: PolkaMeasure.lineToggleRadius).fill(PolkaColor.surface2).frame(height: PolkaSize.lineToggleHeight)
            }
            .padding(.leading, PolkaSize.lineToggleLeft)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(text["polkaPiece.leaf"])
        }
    }

    private func segment(_ by: PolkaPieceLeafing.By, _ title: String, spoken: String, width: CGFloat) -> some View {
        let chosen = leafing.chosen == by
        return Button { leafing.choose(by) } label: {
            Text(title).font(PolkaType.shelfLabel.fixedFont).lineLimit(1)
                .foregroundStyle(chosen ? PolkaColor.ink : PolkaColor.textMuted)
                .frame(width: width, height: PolkaSize.lineToggleHeight)
        }
        .buttonStyle(PolkaPieceLeafStyle(chosen: chosen))
        .polkaSelected(chosen)
        .help(spoken)
        .accessibilityLabel(spoken)
        .accessibilityIdentifier("ml-leaf-\(by.rawValue)")
    }
}

/// A segment on the plate, touched on a whole target's height, which reaches over the line.
private struct PolkaPieceLeafStyle: ButtonStyle {
    let chosen: Bool

    func makeBody(configuration: Configuration) -> some View {
        PolkaPlateStyle(chosen: chosen, cornerRadius: PolkaMeasure.lineToggleRadius).makeBody(configuration: configuration)
            .frame(height: PolkaSize.lineToggleHit, alignment: .bottom)
            .contentShape(Rectangle())
    }
}
