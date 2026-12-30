import SwiftUI

/// «Удалить ноты и оставить PDF?» (canvas IN-17; brief 4.13.8): what stays and what goes, side by side, with the piece's own counts
/// (`sources.notes.removing`), before notes are removed; for notes that are not the main ones too (B-124). In a narrow window and
/// with large text the lists stand one under the other.
struct PolkaRemoveNotesDialog: View {
    let title: String
    let stays: [String]
    let goes: [String]
    let text: UIText
    let confirm: () -> Void
    let close: () -> Void
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.dynamicTypeSize) private var typeSize

    init(removing notes: SourceLayers.Notes, _ answer: NotesRemovingAnswer, of materials: PolkaPieceMaterials, text: UIText,
         confirm: @escaping () -> Void, close: @escaping () -> Void) {
        title = text["polkaMaterials.notes.title" + (notes.isWorking ? materials.onPhotos ? ".photos" : "" : "These")]
        stays = Self.stays(answer.stays, main: !notes.isWorking && materials.layers.working != nil, photos: materials.onPhotos, text)
        goes = Self.goes(answer.goes, text)
        (self.text, self.confirm, self.close) = (text, confirm, close)
    }

    var body: some View {
        let lists = width == .compact || typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: PolkaSpace.md)) : AnyLayout(HStackLayout(spacing: PolkaSpace.md))
        PolkaDialog(title: title, width: PolkaBarMeasure.materialRemoveWidth, close: close) {
            EmptyView()
        } content: {
            lists {
                list("polkaMaterials.notes.stays", stays, sign: .check, ink: PolkaColor.ink)
                list("polkaMaterials.notes.goes", goes, sign: .trash, ink: PolkaColor.danger)
            }
            .fixedSize(horizontal: false, vertical: true)
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(text["polkaMaterials.notes.done"]) {
                    close()
                    confirm()
                }
                .buttonStyle(.polka(.danger))
                .accessibilityIdentifier("ml-notes-remove")
            }
        }
        .onAppear { UIAccessibility.post(notification: .announcement, argument: spoken) }
    }

    private var spoken: String {
        [("polkaMaterials.notes.stays", stays), ("polkaMaterials.notes.goes", goes)].map { text[$0] + ": " + $1.joined(separator: ", ") }.joined(separator: ". ")
    }

    private func list(_ key: String, _ rows: [String], sign: PolkaIconName, ink: Color) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(sign, size: PolkaMeasure.iconMedium)
                Text(text[key]).polkaText(PolkaType.label.sized(PolkaBarMeasure.word)).accessibilityAddTraits(.isHeader)
            }
            .foregroundStyle(ink)
            ForEach(rows, id: \.self) { row in
                Text(row).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(PolkaSpace.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(PolkaColor.surface3, in: RoundedRectangle(cornerRadius: PolkaRadius.lg))
        .accessibilityElement(children: .contain)
    }

    // MARK: - The lists: only what the piece has

    /// `main`: the main notes stay, for others go.
    static func stays(_ stays: NotesRemovingAnswer.Stays, main: Bool, photos: Bool, _ text: UIText) -> [String] {
        var rows = main ? [text["polkaMaterials.notes.stays.main"]] : []
        if let pages = stays.pages, pages > 0 {
            rows.append(text[photos ? "polkaPiece.source.photos" : "polkaPiece.materials.pdf"] + ", " + text.count(photos ? "polkaPiece.source.shots" : "polkaPiece.source.pages", pages))
        }
        if stays.pageMarks > 0 { rows.append(text["polkaMaterials.notes.stays.drawn" + (photos ? ".photos" : "")]) }
        if stays.phrases > 0 { rows.append(text["polkaMaterials.notes.stays.phrases"]) }
        if stays.recordings > 0 { rows.append(text.count("polkaMaterials.notes.stays.recordings", stays.recordings)) }
        return rows
    }

    static func goes(_ goes: NotesRemovingAnswer.Goes, _ text: UIText) -> [String] {
        var rows = [text["polkaMaterials.notes.goes.notes"]]
        let marks = [(name: "fingers", count: goes.fingers), (name: "written", count: goes.marginNotes)].filter { $0.count > 0 }
            .map { text.count("polkaMaterials.notes.goes." + $0.name, $0.count) }
        if marks.count == 2 { rows.append(text.format("polkaMaterials.notes.goes.both", marks[0], marks[1])) } else { rows += marks }
        if goes.drawn > 0 { rows.append(text["polkaMaterials.notes.goes.drawn"]) }
        if goes.corrections > 0 { rows.append(text.count("polkaMaterials.notes.goes.corrections", goes.corrections)) }
        return rows + goes.drafts.map { text.format("polkaMaterials.notes.goes.draft", $0) }
    }
}
