import SwiftUI

/// «PDF | Ноты» in the top bar of a piece that has both (canvas PS-12; brief 4.2.1): which of the two is on the screen, and
/// one touch to the other, on the notes and on the PDF's pages alike. The one on the screen stands on `paper` in an `ink`
/// frame, on a plate of `surface-2`. A piece's recordings are chosen in «Ещё» (PolkaMaterialsList).
struct PolkaSourceSwitch: View {
    @ObservedObject var materials: PolkaPieceMaterials

    var body: some View {
        if materials.pages != nil {
            PolkaSourcePlate(name: materials.text["polkaPiece.materials.switch"]) {
                PolkaSourceTab(title: materials.text["polkaPiece.materials.pdf"], chosen: materials.on == .pdf, action: materials.showPdf)
                    .accessibilityIdentifier("ml-source-pdf")
                PolkaSourceTab(title: materials.text["polkaPiece.materials.notes"], chosen: materials.on == .notes, action: materials.showNotes)
                    .accessibilityIdentifier("ml-source-notes")
            }
        }
    }
}

/// The plate the tabs of a piece's two views stand on.
struct PolkaSourcePlate<Tabs: View>: View {
    let name: String
    @ViewBuilder let tabs: Tabs

    var body: some View {
        HStack(spacing: 0) { tabs }
            .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.lg))
            .fixedSize()
            .accessibilityElement(children: .contain)
            .accessibilityLabel(name)
    }
}

/// One of the piece's two views, by its name.
struct PolkaSourceTab: View {
    let title: String
    let chosen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).polkaText(PolkaType.label).lineLimit(1)
                .padding(.horizontal, PolkaSpace.md)
                .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPlateStyle(chosen: chosen, cornerRadius: PolkaRadius.md))
        .polkaSelected(chosen)
    }
}
