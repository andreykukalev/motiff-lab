import SwiftUI

/// «Недавние» (brief 4.1.1, 4.1.2, 4.1.7; canvas B-12): «Продолжить» with the piece opened last, then the pieces opened
/// last on this iPad (up to eight, `RecentPieces.shown`), each a row that unfolds to what the piece is made of. A tap on
/// «Продолжить» or a row opens the piece where it was left (its resume point, read by the piece screen); the sound does
/// not start by itself (brief 6.8.7). Each row says its key, meter and tempo and where the musician stopped; «Продолжить»
/// says the bars and how they were played («такты 1–8 · 70 % · повтор»). The phrase's name over the title, which the
/// canvas shows in the hand face, is not kept with the resume point and is left out.
struct PolkaLibraryRecent: View {
    let items: [ContinueItem]
    let wide: Bool
    let text: UIText
    let open: (LibraryEntry) -> Void
    let details: (LibraryEntry) -> Void
    @State private var unfolded: Set<URL> = []

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let first = items.first {
                    PolkaLibraryContinue(entry: first.entry, text: text) { open(first.entry) }
                        .padding(.bottom, PolkaSpace.lg)
                }
                ForEach(items) { item in
                    HStack(spacing: 0) {
                        PolkaLibraryRow(entry: item.entry, wide: wide, recent: true, text: text,
                                        open: { open(item.entry) }, details: { details(item.entry) })
                        unfold(item.entry)
                    }
                    .overlay(alignment: .bottom) { PolkaRule(colour: PolkaColor.hair) }
                    if unfolded.contains(item.entry.url) {
                        PolkaLibraryMadeOf(sources: item.entry.sources, text: text)
                            .padding(.vertical, PolkaSpace.sm)
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.immediately)
    }

    /// «Из чего состоит пьеса»: the chevron that unfolds the row.
    private func unfold(_ entry: LibraryEntry) -> some View {
        let open = unfolded.contains(entry.url)
        return Button {
            if open { unfolded.remove(entry.url) } else { unfolded.insert(entry.url) }
        } label: {
            PolkaIcon(open ? .up : .down, size: PolkaMeasure.iconMedium)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper))
        .accessibilityLabel(text.format("polkaLibrary.madeOf.spoken", entry.title))
        .accessibilityValue(text[open ? "polkaLibrary.group.open" : "polkaLibrary.group.folded"])
    }
}

/// «Продолжить» (canvas B-12): the brass Play circle, «Продолжить» over the piece's title, and at the end where the
/// musician stopped and how it was played, in an `ink` frame.
struct PolkaLibraryContinue: View {
    let entry: LibraryEntry
    let text: UIText
    let open: () -> Void
    @EnvironmentObject private var facts: PolkaLibraryFacts

    /// «такты 1–8 · 70 % · повтор / левая рука»; nil while nothing is known of where the musician stopped (a dash alone
    /// at the card's end says nothing).
    private var stopped: String? {
        let card = facts.cards[entry.url]
        guard PolkaLibraryFactsWords.knowsStop(card, entry: entry) else { return nil }
        let played = PolkaLibraryFactsWords.played(card?.stopped, text: text)
        let place = PolkaLibraryFactsWords.stopped(card, entry: entry, text: text)
        return ([place] + played).joined(separator: PolkaLibraryFactsWords.separator)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        Button(action: open) {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(.play, size: PolkaMeasure.iconLarge)
                    .foregroundStyle(PolkaColor.onBrass)
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                    .background(PolkaColor.brass, in: Circle())
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(text["polkaLibrary.continue"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                    Text(entry.title).polkaText(PolkaType.titleItem).foregroundStyle(PolkaColor.ink).lineLimit(1)
                }
                Spacer(minLength: PolkaSpace.md)
                if let stopped {
                    Text(stopped).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                }
            }
            .padding(PolkaSpace.md)
            .frame(maxWidth: .infinity)
            .contentShape(shape)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.lg))
        .overlay { shape.strokeBorder(PolkaColor.ink, lineWidth: PolkaMeasure.controlBorderWidth) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaLibrary.continue.spoken", entry.title))
        .accessibilityValue(stopped.map { text.format("polkaLibrary.stopped.line", $0) } ?? "")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, open)
    }
}

/// «Из чего состоит пьеса» (brief 4.1.7; canvas B-12): a card of the piece's materials, each its icon and name.
struct PolkaLibraryMadeOf: View {
    let sources: [LibrarySource]
    let text: UIText

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        VStack(alignment: .leading, spacing: 0) {
            Text(text["polkaLibrary.madeOf"])
                .polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
                .padding(.horizontal, PolkaSpace.md)
                .frame(minHeight: PolkaSize.touchMin, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            ForEach(sources.filter { $0.polkaWords != nil }, id: \.self) { source in
                HStack(spacing: PolkaSpace.md) {
                    PolkaLibraryMaterialTile(source: source)
                    Text(source.polkaWords.map { text[$0] } ?? "").polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.ink)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, PolkaSpace.md)
                .frame(minHeight: PolkaSize.touchMin)
                .overlay(alignment: .top) { PolkaRule() }
                .accessibilityElement(children: .combine)
            }
        }
        .background(PolkaColor.surface3, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.hair, lineWidth: PolkaSize.lineWidth) }
        .padding(.leading, PolkaSpace.sm)
    }
}
