import SwiftUI

/// One piece in the library's list (brief 6.8.2 item 1, 4.1.2, 4.1.7; canvas B-58, B-12, P-05): one compact row, its title
/// in `title-item` (the words searched for marked on `band`, B-59) and its composer under it; then in landscape its key and
/// meter, its tags, what it is made of as small icons on `surface-3` tiles and where the musician stopped; in portrait the
/// key and meter follow the composer and the tags are left out. A recent piece (B-12) says its tempo too, and «остановились:
/// …» in words. Its card (`PolkaLibraryFacts`) is asked for as the row comes into view. While pieces are chosen («Выбрать»)
/// a tick box leads the row and a tap ticks it; else a tap opens the piece, and its details («Сведения о пьесе», B-61) open
/// from the button at its end, its context menu and its VoiceOver actions.
struct PolkaLibraryRow: View {
    let entry: LibraryEntry
    let wide: Bool
    var recent = false
    /// The words searched for, marked in the title and the composer.
    var marked: [String] = []
    /// Ticked or not while pieces are chosen; nil otherwise.
    var choice: Bool?
    let text: UIText
    let open: () -> Void
    let details: () -> Void
    @EnvironmentObject private var facts: PolkaLibraryFacts

    private var card: PolkaPieceCard? { facts.cards[entry.url] }
    private var stopped: String { PolkaLibraryFactsWords.stopped(card, entry: entry, text: text) }

    var body: some View {
        HStack(spacing: 0) {
            row
            if choice == nil { detailsButton }
        }
        // A recent piece's line runs under its arrow too, so «Недавние» draws it.
        .overlay(alignment: .bottom) { if !recent { PolkaRule(colour: PolkaColor.hair) } }
    }

    /// The piece: a tap opens it (or ticks it while pieces are chosen); its details in its context menu as well.
    private var row: some View {
        Button(action: open) {
            HStack(spacing: PolkaSpace.md) {
                if let choice { PolkaLibraryTick(on: choice) }
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    PolkaLibraryMarked(words: entry.title, marked: marked)
                        .polkaText(PolkaType.titleItem).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    HStack(spacing: 0) {
                        PolkaLibraryMarked(words: entry.composer ?? text["polkaLibrary.noComposer"], marked: marked)
                        if !wide {
                            Text(verbatim: PolkaLibraryFactsWords.separator)
                            PolkaLibraryKeyLine(entry: entry, card: card, tempo: false, text: text)
                        }
                    }
                    .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if wide { columns }
                PolkaLibraryMaterials(sources: entry.sources, text: text)
                    .frame(width: PolkaMeasure.libraryMaterialsColumn, alignment: .leading)
                if !recent || !wide {
                    stoppedText.frame(width: PolkaMeasure.libraryStoppedColumn, alignment: .trailing)
                }
            }
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.control)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.xs))
        .contextMenu {
            Button(action: details) { Label { Text(text["polkaLibrary.details"]) } icon: { PolkaIcon(.info) } }
        }
        .task(id: entry.url) { if entry.sources.contains(.notes) { await facts.want(entry.url) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaLibrary.row.spoken", entry.title, entry.composer ?? text["polkaLibrary.noComposer"]))
        .accessibilityValue(spoken)
        .accessibilityAddTraits(choice == true ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, open)
        .accessibilityAction(named: text["polkaLibrary.details"], details)
    }

    /// «Сведения о пьесе» at the row's end, a touch target of its own (Andrei, 2026-12-16, for B-61, whose way in the
    /// canvas leaves undrawn): the button of the long press's menu, named «Сведения о пьесе, ‹название›» for VoiceOver.
    private var detailsButton: some View {
        Button(action: details) {
            PolkaIcon(.info, size: PolkaMeasure.iconMedium)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper))
        .accessibilityLabel(text.format("polkaLibrary.details.spoken", entry.title))
    }

    /// Landscape's columns between the piece and its materials: the key and meter, the tags and where it stopped (B-58);
    /// for a recent piece the key, meter and tempo and «остановились: …» (B-12).
    @ViewBuilder private var columns: some View {
        if recent {
            PolkaLibraryKeyLine(entry: entry, card: card, tempo: true, text: text)
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink).lineLimit(1)
                .frame(width: PolkaMeasure.libraryRecentFactsColumn, alignment: .leading)
            Text(text.format("polkaLibrary.stopped.line", stopped))
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                .frame(width: PolkaMeasure.libraryRecentStoppedColumn, alignment: .leading)
        } else {
            PolkaLibraryKeyLine(entry: entry, card: card, tempo: false, text: text)
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2).lineLimit(1)
                .frame(width: PolkaMeasure.libraryKeyColumn, alignment: .leading)
            PolkaLibraryTags(tags: entry.tags)
                .frame(width: PolkaMeasure.libraryTagsColumn, alignment: .leading)
        }
    }

    private var stoppedText: some View {
        Text(stopped).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
    }

    /// The row's facts for VoiceOver: the key and meter (and whether the key is inferred), the materials, where it stopped.
    private var spoken: String {
        [PolkaLibraryFactsWords.spokenKey(entry: entry, card: card, text: text),
         PolkaLibraryMaterials.spoken(entry.sources, text),
         text.format("polkaLibrary.stopped.line", stopped)]
            .filter { !$0.isEmpty }.joined(separator: ", ")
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
            .overlay { RoundedRectangle(cornerRadius: PolkaRadius.xs).strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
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
