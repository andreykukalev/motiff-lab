import SwiftUI

/// «Недавние» (brief 4.1.1, 4.1.2, 4.1.7; canvas B-12; kit rules, «Библиотека: карточка пьесы»): «Продолжить» with the
/// piece opened last, then the pieces opened last on this iPad (up to eight, `RecentPieces.shown`), each the library's card
/// (Andrei's answer 6 of 17.12), which says what the piece is made of, and on its second line its tempo and how it was
/// played. A tap on «Продолжить» or a card opens the piece where it was left (its resume point, read by the piece screen);
/// the sound does not start by itself (brief 6.8.7). «Продолжить» says the bars and how they were played («1–8 ·
/// 70 % · повтор»), and beside the title the own phrase or part the piece stopped at, by the musician's name of it in
/// their hand («Ваше место», kit rules 108).
struct PolkaLibraryRecent: View {
    let items: [ContinueItem]
    let layout: PolkaLibraryCardLayout
    let text: UIText
    let open: (LibraryEntry) -> Void
    /// What a card's «⋯» offers for its piece.
    let more: (LibraryEntry) -> [PolkaAction]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: PolkaSpace.sm) {
                if let first = items.first {
                    PolkaLibraryContinue(entry: first.entry, text: text) { open(first.entry) }
                        .padding(.bottom, PolkaSpace.sm)
                }
                ForEach(items) { item in
                    PolkaLibraryCard(entry: item.entry, layout: layout, recent: true, text: text,
                                     open: { open(item.entry) }, more: more(item.entry))
                }
            }
            .padding(.vertical, PolkaSpace.sm)
            .probeList("Недавние")
        }
        .scrollDismissesKeyboard(.immediately)
    }
}

/// «Продолжить» (canvas B-12): the brass Play circle, «Продолжить» over the piece's title with the own phrase or part
/// the musician stopped at beside it (its name in their hand, as on every card), and at the end the bars and how they
/// were played, in an `ink` frame.
struct PolkaLibraryContinue: View {
    let entry: LibraryEntry
    let text: UIText
    let open: () -> Void
    @EnvironmentObject private var facts: PolkaLibraryFacts

    /// Where the musician stopped and how it was played, «70 % · повтор / левая рука»; nil while nothing is known of
    /// where they stopped (a dash alone at the card's end says nothing).
    private var stopped: (place: PolkaLibraryFactsWords.Place, played: [String])? {
        let card = facts.cards[entry.url]
        let place = PolkaLibraryFactsWords.place(card, entry: entry, text: text)
        guard place != .notOpened, place != .unknown else { return nil }
        return (place, PolkaLibraryFactsWords.played(card?.stopped, text: text))
    }

    /// «1–8 · 70 % · повтор» as VoiceOver says it («такты 1–8 · …»).
    private var spoken: String? {
        stopped.map { ([PolkaLibraryFactsWords.placeWords($0.place, spoken: true, text: text)] + $0.played).joined(separator: PolkaLibraryFactsWords.separator) }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        let left = stopped
        let shown = left.map { PolkaLibraryFactsWords.continuing($0.place) }
        ProbeButton(action: open) {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(.play, size: PolkaMeasure.iconLarge)
                    .foregroundStyle(PolkaColor.onBrass)
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                    .background(PolkaColor.brass, in: Circle())
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(text["polkaLibrary.continue"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                    HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                        Text(entry.title).polkaText(PolkaType.titleItem).foregroundStyle(PolkaColor.ink).lineLimit(1)
                        if let own = shown?.beside {
                            PolkaLibraryFactsWords.placeText(own, plain: PolkaType.caption, colour: PolkaColor.textMuted, text: text)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: PolkaSpace.md)
                if let left, let shown {
                    Text(([PolkaLibraryFactsWords.placeWords(shown.end, text: text)] + left.played).joined(separator: PolkaLibraryFactsWords.separator))
                        .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                }
            }
            .padding(PolkaSpace.md)
            .frame(maxWidth: .infinity)
            .contentShape(shape)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.lg))
        .overlay { shape.strokeBorder(PolkaColor.ink, lineWidth: PolkaMeasure.controlBorderWidth) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaLibrary.continue.spoken", entry.title))
        .accessibilityValue(spoken.map { text.format("polkaLibrary.place.line", $0) } ?? "")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, open)
    }
}
