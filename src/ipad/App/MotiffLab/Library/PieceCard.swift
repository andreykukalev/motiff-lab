import SwiftUI

/// «Продолжить» (spec library-on-call §3): the pieces opened last on this iPad, the last first, a card each in a row that
/// scrolls sideways, in the library's panel (without the piece open) and in «Вся библиотека». Nothing when there is none.
/// In «Вся библиотека» a card's long press offers what a line's does (`PieceActions`: its properties, where its title is
/// changed, and Delete; v1.13, E-lib-1); the panel's cards only open (spec library-on-call §2: properties are the full
/// library's).
struct ContinueShelf: View {
    let items: [ContinueItem]
    let summaries: [URL: PieceSummary]
    let text: UIText
    /// The cards' width: the panel's narrower than the full library's.
    var cardWidth: CGFloat = 128
    /// A piece's properties and its deletion, from a card's long press; nil in the panel.
    var edit: ((LibraryEntry) -> Void)?
    var delete: ((URL) -> Void)?
    let open: (URL) -> Void

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
                Text(text["library.continue"]).overline()
                    .accessibilityAddTraits(.isHeader)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CGFloat.ds("s-4")) {
                        ForEach(items) { item in
                            card(item)
                        }
                    }
                    // The cards' shadows are not cut at the row's edges.
                    .padding(.vertical, CGFloat.ds("s-1"))
                }
            }
        }
    }

    @ViewBuilder private func card(_ item: ContinueItem) -> some View {
        let shown = PieceCard(item: item, summary: summaries[item.entry.url], text: text, width: cardWidth) { open(item.entry.url) }
        if let edit, let delete {
            shown
                .modifier(PieceActions(text: text, edit: { edit(item.entry) }, delete: { delete(item.entry.url) }))
                .accessibilityAction(named: text["library.properties"]) { edit(item.entry) }
        } else {
            shown
        }
    }
}

/// One card of «Продолжить»: a picture of the page as the player left the piece (`PiecePictures`, taken on this iPad), or
/// the icon of what the piece is until one is taken; its title, and its composer (else what kind of piece) with when it
/// was opened; the piece's memo in one line once its map was read on this iPad (`PieceMemoLines`, v1.15), and under it the
/// place passed last with its doors once it closed with one (v1.16 path memory); under them what it holds, as its line
/// shows it (`SourceIcons`, v1.13), cut at the card's edge (E-lib-5). A tap opens it where it was left.
struct PieceCard: View {
    let item: ContinueItem
    let summary: PieceSummary?
    let text: UIText
    var width: CGFloat = 128
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                picture
                    .frame(width: width, height: (width * 0.61).rounded())
                    .clipShape(RoundedRectangle(cornerRadius: CGFloat.ds("r-s")))
                    .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-s")).strokeBorder(Color.ds("hairline")))
                Text(item.entry.title)
                    .font(DesignTokens.font(display: true, weight: 500, size: 17, relativeTo: .headline))
                    .foregroundStyle(Color.ds("ink"))
                    .lineLimit(1)
                Text(meta)
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
                    .lineLimit(1)
                ForEach([memo, path].compactMap { $0 }, id: \.self) { line in
                    Text(line)
                        .dsType(.caption)
                        .foregroundStyle(Color.ds("ink-2"))
                        .lineLimit(1)
                }
                SourceIcons(sources: item.entry.sources, text: text)
                    .frame(width: width, alignment: .leading)
                    .clipped()
            }
            .frame(width: width, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(([item.entry.title, meta] + [memo, path].compactMap { $0 } + (item.entry.sources.isEmpty ? [] : [SourceIcons.label(item.entry.sources, text)])).joined(separator: ", "))
        .accessibilityHint(text["library.continueHint"])
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private var picture: some View {
        let file = item.entry.url
        if let image = PiecePictures.image(for: file.lastPathComponent, folder: file.deletingLastPathComponent()) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: width, height: (width * 0.61).rounded(), alignment: .top)
                .clipped()
                .background(Color.ds("paper"))
        } else {
            Icon(name: Self.icon(summary), size: CGFloat.ds("icon-l"))
                .foregroundStyle(Color.ds("ink-2"))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.ds("surface-2"))
        }
    }

    /// The piece's memo in one line, kept when its map was last read on this iPad; nil before.
    private var memo: String? { PieceMemoLines.line(for: item.entry.url, language: text.language) } // E-memo-3

    /// The place passed last and its next door, kept as the piece last closed on this iPad; nil before (E-path-8).
    private var path: String? { PieceMemoLines.line(for: item.entry.url, language: text.language, kind: .path) }

    /// The composer, else what kind of piece it is, and when it was opened: «Бетховен · вчера».
    private var meta: String {
        let opened = LibraryShelf.when(item.opened, text)
        return [item.entry.composer ?? Self.kind(summary, text), opened].compactMap { $0 }.joined(separator: " · ")
    }

    /// The icon of what the piece shows: its recording while it has no notes, its PDF, else its notes.
    static func icon(_ summary: PieceSummary?) -> String {
        guard let summary else { return "notes" }
        if summary.isRecordingOnly { return "mic" }
        return summary.hasNotes ? "notes" : "pages"
    }

    /// What kind of piece, when it is not a file the player opened: scanned, from a recording, a PDF, or a recording with no
    /// notes yet (v1.1, finding 29).
    static func kind(_ summary: PieceSummary?, _ text: UIText) -> String? {
        guard let summary else { return nil }
        if summary.isRecordingOnly { return text["library.source.recording"] }
        if !summary.hasNotes { return text["library.pdf"] }
        return switch summary.origin {
        case "scanned": text["library.scanned"]
        case "transcribed": text["library.recorded"]
        default: nil
        }
    }
}
