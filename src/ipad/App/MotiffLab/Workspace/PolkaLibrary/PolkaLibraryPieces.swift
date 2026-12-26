import SwiftUI

/// The pieces of the library in their groups (brief 6.8.2 items 1, 3, 5; kit rules, «Библиотека: карточка пьесы»; canvas
/// L2-01…L2-04, L2-06, B-60): a lazy list of cards on `ground`, so hundreds of pieces scroll without making a card out of
/// sight; from 20 pieces the groups' headers (`group-letter` and the count) stay at the top while their pieces scroll; a
/// composer's or a date's group folds; the letters at the list's edge, in every width, lead to a letter without scrolling
/// the whole list, the letter of the group at the top marked. Under the pieces, `footer` (the pieces the app carries,
/// while the library is small). While pieces are chosen («Выбрать», `chosen` not nil) a tap on a card ticks it instead of
/// opening it.
struct PolkaLibraryPieces<Footer: View>: View {
    let list: PolkaLibraryList
    let layout: PolkaLibraryCardLayout
    let text: UIText
    let folded: Set<String>
    let fold: (PolkaLibraryList.Group) -> Void
    let open: (LibraryEntry) -> Void
    /// What a card's «⋯» offers for its piece.
    let more: (LibraryEntry) -> [PolkaAction]
    var chosen: Set<URL>?
    var choose: (LibraryEntry) -> Void = { _ in }
    @ViewBuilder let footer: Footer
    /// The groups whose headers are in view, which only the index reads (no per-card reader: docs/performance.md).
    @State private var shown = PolkaLibraryShownGroups()

    var body: some View {
        let index = list.index
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PolkaSpace.sm, pinnedViews: [.sectionHeaders]) {
                    ForEach(list.groups) { group in
                        if group.kind == .all {
                            cards(group)
                        } else {
                            Section {
                                if !folded.contains(group.id) { cards(group) }
                            } header: {
                                PolkaLibraryGroupHeader(group: group, folded: folded.contains(group.id), text: text) { fold(group) }
                                    .id(group.id)
                                    .onAppear { shown.appeared(group.id) }
                                    .onDisappear { shown.left(group.id) }
                            }
                        }
                    }
                    footer.padding(.vertical, PolkaSpace.xxl)
                }
                .padding(.trailing, index.isEmpty ? 0 : PolkaSize.touchMin)
                .probeList("Библиотека")
            }
            .scrollDismissesKeyboard(.immediately)
            .accessibilityIdentifier("ml-library-list")
            .overlay(alignment: .trailing) {
                if !index.isEmpty {
                    PolkaLibraryIndex(list: list, shown: shown, language: text.language, text: text) { letter in
                        proxy.scrollTo(letter.group, anchor: .top)
                    }
                }
            }
        }
    }

    private func cards(_ group: PolkaLibraryList.Group) -> some View {
        ForEach(group.pieces) { entry in
            PolkaLibraryCard(entry: entry, layout: layout, marked: list.searched, choice: chosen.map { $0.contains(entry.url) },
                             text: text, open: { chosen == nil ? open(entry) : choose(entry) }, more: more(entry))
        }
    }
}

/// The groups whose headers are in view, in no order (the list knows it): written as the headers come and go, read by the
/// index for the letter at the top. Written only from the headers' appearing, on the main thread.
final class PolkaLibraryShownGroups: ObservableObject {
    @Published private(set) var ids: Set<String> = []

    func appeared(_ id: String) { ids.insert(id) }
    func left(_ id: String) { ids.remove(id) }
}

/// A group's header (kit rules, «Группы»; L2-01): its letter, composer or time in `group-letter` with its count muted, on
/// `ground`, no rule; a composer's or a time's folds with its chevron (B-60), staying at the list's top while its pieces
/// scroll.
struct PolkaLibraryGroupHeader: View {
    let group: PolkaLibraryList.Group
    let folded: Bool
    let text: UIText
    let fold: () -> Void

    var body: some View {
        Group {
            if case .letter = group.kind {
                words.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            } else {
                Button(action: fold) {
                    HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                        PolkaIcon(folded ? .right : .down, size: PolkaMeasure.iconSmall)
                        words
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.xs))
                .accessibilityLabel(text.format("polkaLibrary.group.spoken", name, count))
                .accessibilityValue(text[folded ? "polkaLibrary.group.folded" : "polkaLibrary.group.open"])
                .accessibilityAddTraits(.isHeader)
            }
        }
        .foregroundStyle(PolkaColor.ink)
        .padding(.horizontal, PolkaSpace.xs)
        .padding(.top, PolkaSpace.lg)
        .padding(.bottom, PolkaSpace.sm)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .bottomLeading)
        .background(PolkaColor.ground)
    }

    private var words: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            Text(name).polkaText(PolkaType.groupLetter).lineLimit(1)
            Text(count).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            Spacer(minLength: 0)
        }
    }

    private var count: String { text.count("polkaLibrary.pieces", group.pieces.count) }

    private var name: String {
        switch group.kind {
        case .letter(let letter): letter
        case .composer(let composer): composer ?? text["polkaLibrary.group.noComposer"]
        case .when(let when): text["polkaLibrary.group." + when.rawValue]
        case .all: ""
        }
    }
}
