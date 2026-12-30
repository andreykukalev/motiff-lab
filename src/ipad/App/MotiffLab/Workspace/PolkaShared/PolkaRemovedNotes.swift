import SwiftUI

/// The notes removed from the piece, under its materials, each with «Вернуть»: a removal can be taken back once its message is gone,
/// or where it came from another iPad.
struct PolkaRemovedNotes: View {
    @ObservedObject var materials: PolkaPieceMaterials
    let keeper: any PolkaMaterialsKeeping
    @Environment(\.polkaPanelLeave) private var leave

    var body: some View {
        let text = materials.text
        VStack(alignment: .leading, spacing: 0) {
            PolkaPanelHeading(title: text["polkaMaterials.notes.gone"])
            ForEach(materials.layers.removedNotes) { notes in
                let name = materials.name(of: notes)
                HStack(spacing: PolkaSpace.sm) {
                    VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                        Text(name).polkaText(PolkaType.label.sized(PolkaBarMeasure.word)).foregroundStyle(PolkaColor.ink).lineLimit(2)
                        if let at = notes.at {
                            Text(text.format("polkaMaterials.notes.gone.when", SourceLayers.shortDate(at, text)))
                                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    Button(text["polkaPiece.bringBack"]) {
                        keeper.bringBack(notes, in: materials)
                        leave?()
                    }
                    .buttonStyle(.polka(.normal, place: .panel, sides: PolkaBarMeasure.statusGap))
                    .accessibilityLabel(text.format("polkaMaterials.notes.gone.back", name))
                    .accessibilityIdentifier("ml-material-back-" + notes.id)
                }
                .frame(minHeight: PolkaBarMeasure.materialRow)
            }
        }
        .padding(.top, PolkaSpace.sm)
        .accessibilityElement(children: .contain)
    }
}
