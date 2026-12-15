import SwiftUI

/// «Мои правки» in «Вид», below `LayersList` (`ScoreBar`; More's until v1.12): a rule, the switch, its one line, and while
/// on, the notes whose corrections no longer fit, each with «Убрать»; nothing before the piece has corrections. The switch
/// waits while the roll's note editor holds a draft (music-core refuses it then).
struct EditsLayerSection: View {
    @ObservedObject var checkModel: CheckModel
    let text: UIText
    /// The notes listed at most; the others come up as these are taken out.
    static let listed = 4

    var body: some View {
        if let edits = checkModel.editsLayer, edits.shows {
            let editing = checkModel.noteEditor != nil
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                Rectangle().fill(Color.ds("hairline")).frame(height: 1)
                Toggle(text["edits.title"], isOn: Binding(get: { edits.on }, set: { checkModel.switchEdits(on: $0) }))
                    .dsType(.label)
                    .foregroundStyle(Color.ds("ink"))
                    .tint(Color.ds("accent"))
                    .disabled(editing)
                    .accessibilityHint(text["settings.editsLayerHint"])
                Text(editing ? text["padEdits.saveEditFirst"] : edits.stateLine(text))
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
                let rows = edits.on ? edits.unfitNotes : []
                if !rows.isEmpty {
                    Text(text["edits.unfitHeading"]).overline().padding(.top, CGFloat.ds("s-1"))
                    ForEach(Array(rows.prefix(Self.listed))) { note in row(note, editing: editing) }
                    if rows.count > Self.listed {
                        Text(text.format("padEdits.more", String(rows.count - Self.listed)))
                            .dsType(.caption)
                            .foregroundStyle(Color.ds("ink-2"))
                    }
                }
            }
            .padding(.top, CGFloat.ds("s-2"))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(text["edits.title"])
        }
    }

    /// A note's corrections that no longer fit: amber, as the player's own marks, its bar and why, and «Убрать».
    private func row(_ note: EditsLayerState.UnfitNote, editing: Bool) -> some View {
        HStack(alignment: .center, spacing: CGFloat.ds("s-2")) {
            Circle()
                .fill(Color.ds("amber"))
                .frame(width: CGFloat.ds("s-2"), height: CGFloat.ds("s-2"))
                .accessibilityHidden(true)
            Text(text.format("padEdits.unfitRow", String(note.bar), note.reasons.joined(separator: ", ")))
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink"))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CGFloat.ds("s-2"))
            Button(text["edits.drop"]) { checkModel.dropUnfitEdits([note.id]) }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                .disabled(editing)
                .accessibilityHint(text["edits.dropHint"])
        }
        .accessibilityElement(children: .contain)
    }
}
