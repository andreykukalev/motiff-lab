import SwiftUI

/// «Продолжить» (spec library-on-call §3): the pieces opened last on this iPad, the last first, a card each in a row that
/// scrolls sideways, in the library's panel (without the piece open) and in «Вся библиотека». Nothing when there is none.
struct ContinueShelf: View {
    let items: [ContinueItem]
    let summaries: [URL: PieceSummary]
    let text: UIText
    /// The cards' width: the panel's narrower than the full library's.
    var cardWidth: CGFloat = 128
    let open: (URL) -> Void

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
                Text(text["library.continue"]).overline()
                    .accessibilityAddTraits(.isHeader)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CGFloat.ds("s-4")) {
                        ForEach(items) { item in
                            PieceCard(item: item, summary: summaries[item.entry.url], text: text, width: cardWidth) { open(item.entry.url) }
                        }
                    }
                    // The cards' shadows are not cut at the row's edges.
                    .padding(.vertical, CGFloat.ds("s-1"))
                }
            }
        }
    }
}

/// One card of «Продолжить»: a picture of the page as the player left the piece (`PiecePictures`, taken on this iPad), or
/// the icon of what the piece is until one is taken; its title, and its composer (else what kind of piece) with when it
/// was opened. A tap opens it where it was left.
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
            }
            .frame(width: width, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([item.entry.title, meta].joined(separator: ", "))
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

    /// The composer, else what kind of piece it is, and when it was opened: «Бетховен · вчера».
    private var meta: String {
        let opened = item.opened.formatted(.relative(presentation: .named).locale(Locale(identifier: text.language)))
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
