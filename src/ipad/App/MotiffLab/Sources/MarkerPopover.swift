import SwiftUI

/// A marker tapped on the score (testing item 33): how the bar differs, heard as the version plays it, and the way to the
/// version in Sources; nothing is taken from the score here. Its card at the marker is `DraftCardAtMark`'s (v1.4 a-1).
struct MarkerPopover: View {
    @ObservedObject var sourcesModel: SourcesModel
    let text: UIText
    let pick: SourcesModel.MarkerPick

    var body: some View {
        let bar = sourcesModel.versions.bars.first { $0.bar == pick.bar }
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text.format("merge.markerTitle", String(pick.bar), sourcesModel.versions.shown?.name ?? "")).overline()
            if let bar {
                Text(bar.marker).dsType(.label).foregroundStyle(Color.ds("ink"))
            }
            HStack(spacing: CGFloat.ds("s-2")) {
                Button { sourcesModel.hearMarkerVersion() } label: {
                    Label { Text(text["merge.asInVersion"]) } icon: { Icon(name: "play", size: CGFloat.ds("icon-s")) }
                }
                .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                Button(text["sources.title"]) { sourcesModel.openSourcesFromMarker() }
                    .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text.format("merge.markerTitle", String(pick.bar), sourcesModel.versions.shown?.name ?? ""))
    }
}
