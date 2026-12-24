import SwiftUI

/// «PDF | Ноты» in the top bar of a piece that has both (canvas PS-12; brief 4.2.1): which of the two is on the screen, and
/// one touch to the other, on the notes and on the PDF's pages alike. The one on the screen stands on `paper` in an `ink`
/// frame, on a plate of `surface-2`. A piece's recordings are chosen in «Ещё» (PolkaMaterialsList).
struct PolkaSourceSwitch: View {
    @ObservedObject var materials: PolkaPieceMaterials

    var body: some View {
        if materials.pages != nil {
            HStack(spacing: 0) {
                button(materials.text["polkaPiece.materials.pdf"], .pdf, id: "ml-source-pdf", action: materials.showPdf)
                button(materials.text["polkaPiece.materials.notes"], .notes, id: "ml-source-notes", action: materials.showNotes)
            }
            .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.lg))
            .fixedSize()
            .accessibilityElement(children: .contain)
            .accessibilityLabel(materials.text["polkaPiece.materials.switch"])
        }
    }

    private func button(_ title: String, _ source: PolkaPieceMaterials.Source, id: String, action: @escaping () -> Void) -> some View {
        let chosen = materials.on == source
        return Button(action: action) {
            Text(title).polkaText(PolkaType.label).lineLimit(1)
                .padding(.horizontal, PolkaSpace.md)
                .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPlateStyle(chosen: chosen, cornerRadius: PolkaRadius.md))
        .polkaSelected(chosen)
        .accessibilityIdentifier(id)
    }
}
