import SwiftUI

/// One piece in the library's list (brief 6.8.2 item 1, 4.1.7; canvas B-58, B-12, P-05): one compact row, its title in
/// `title-item` and its composer under it, its tags (landscape), and what it is made of as small icons on `surface-3`
/// tiles, each named for VoiceOver. A tap opens the piece; its details («Сведения о пьесе», B-61) are in the row's
/// context menu and its VoiceOver actions. The key, the meter and where the musician stopped, which the canvas shows,
/// are not in the library's summary of a piece yet (a question, track note claude-v20-s1-library).
struct PolkaLibraryRow: View {
    let entry: LibraryEntry
    let wide: Bool
    let text: UIText
    let open: () -> Void
    let details: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: PolkaSpace.md) {
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(entry.title).polkaText(PolkaType.titleItem).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    Text(entry.composer ?? text["polkaLibrary.noComposer"])
                        .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if wide {
                    PolkaLibraryTags(tags: entry.tags)
                        .frame(width: PolkaMeasure.libraryTagsColumn, alignment: .leading)
                }
                PolkaLibraryMaterials(sources: entry.sources, text: text)
                    .frame(width: PolkaMeasure.libraryMaterialsColumn, alignment: .leading)
            }
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.control)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.xs))
        .overlay(alignment: .bottom) { Rectangle().fill(PolkaColor.hair).frame(height: PolkaMeasure.lineWidth) }
        .contextMenu {
            Button(action: details) { Label { Text(text["polkaLibrary.details"]) } icon: { PolkaIcon(.info) } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaLibrary.row.spoken", entry.title, entry.composer ?? text["polkaLibrary.noComposer"]))
        .accessibilityValue(PolkaLibraryMaterials.spoken(entry.sources, text))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, open)
        .accessibilityAction(named: text["polkaLibrary.details"], details)
    }
}

/// A piece's tags as small chips in a `line` frame (they are words about the piece, not controls): the first two, as
/// the canvas's column holds them; all of them are in its details.
struct PolkaLibraryTags: View {
    let tags: [String]

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            ForEach(tags.prefix(2), id: \.self) { tag in PolkaLibraryChip(title: tag) }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// A tag's chip.
struct PolkaLibraryChip: View {
    let title: String

    var body: some View {
        Text(title)
            .polkaText(PolkaType.small)
            .foregroundStyle(PolkaColor.ink)
            .lineLimit(1)
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaSpace.xs)
            .overlay { RoundedRectangle(cornerRadius: PolkaRadius.xs).strokeBorder(PolkaColor.line, lineWidth: PolkaMeasure.lineWidth) }
    }
}

/// What a piece is made of, as small icons on `surface-3` tiles (canvas B-12, B-58: notes, PDF, recording, draft).
struct PolkaLibraryMaterials: View {
    let sources: [LibrarySource]
    let text: UIText

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            ForEach(sources.filter { $0.polkaIcon != nil }, id: \.self) { source in
                PolkaLibraryMaterialTile(source: source)
            }
        }
        .accessibilityHidden(true)
    }

    /// The materials in words, for VoiceOver: «ноты, PDF, запись».
    static func spoken(_ sources: [LibrarySource], _ text: UIText) -> String {
        sources.compactMap { source in source.polkaWords.map { text[$0] } }.joined(separator: ", ")
    }
}

/// One material's icon on its tile.
struct PolkaLibraryMaterialTile: View {
    let source: LibrarySource

    var body: some View {
        if let icon = source.polkaIcon {
            PolkaIcon(icon, size: PolkaMeasure.iconSmall)
                .foregroundStyle(PolkaColor.ink)
                .frame(width: PolkaMeasure.materialTile, height: PolkaMeasure.materialTile)
                .background(PolkaColor.surface3, in: RoundedRectangle(cornerRadius: PolkaRadius.xs))
        }
    }
}

extension LibrarySource {
    /// The kit's icon of a material (canvas B-12: «ноты» note, «PDF» pdf, «запись» wave, «черновик» draft; the others by
    /// the kit's names, a question for Andrei); nil for the guitar's draft, which leaves the app in 2.0 (0041, 5).
    var polkaIcon: PolkaIconName? {
        switch self {
        case .pdf: .pdf
        case .notes: .note
        case .scanned: .read
        case .heard: .approx
        case .recording: .wave
        case .photos: .camera
        case .midi: .keys
        case .marks: .pencil
        case .drafts: .draft
        case .guitar: nil
        }
    }

    /// The material's name (brief 4.1.7), its words' key.
    var polkaWords: String? {
        switch self {
        case .pdf: "polkaLibrary.material.pdf"
        case .notes: "polkaLibrary.material.notes"
        case .scanned: "polkaLibrary.material.scanned"
        case .heard: "polkaLibrary.material.heard"
        case .recording: "polkaLibrary.material.recording"
        case .photos: "polkaLibrary.material.photos"
        case .midi: "polkaLibrary.material.midi"
        case .marks: "polkaLibrary.material.marks"
        case .drafts: "polkaLibrary.material.drafts"
        case .guitar: nil
        }
    }
}
