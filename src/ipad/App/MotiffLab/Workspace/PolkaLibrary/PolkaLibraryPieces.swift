import SwiftUI

/// The pieces of the library in their groups (brief 6.8.2 items 1, 3, 5; canvas B-58, B-59, B-60, P-05): a lazy list of
/// compact rows, so hundreds of pieces scroll without making a row out of sight; its columns named over it in landscape;
/// the groups' headers stay at the top while their pieces scroll; a composer's or a date's group folds, its count beside
/// it; ordered by title, the letters at the list's edge lead to a letter without scrolling the whole list. Under the
/// pieces, `footer` (the pieces the app carries, while the library is small). While pieces are chosen («Выбрать», `chosen`
/// not nil) a tap on a row ticks it instead of opening it.
struct PolkaLibraryPieces<Footer: View>: View {
    let list: PolkaLibraryList
    let wide: Bool
    let indexed: Bool
    let text: UIText
    let folded: Set<String>
    let fold: (PolkaLibraryList.Group) -> Void
    let open: (LibraryEntry) -> Void
    let details: (LibraryEntry) -> Void
    var chosen: Set<URL>?
    var choose: (LibraryEntry) -> Void = { _ in }
    @ViewBuilder let footer: Footer

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    if wide { columns }
                    ForEach(list.groups) { group in
                        Section {
                            if !folded.contains(group.id) {
                                ForEach(group.pieces) { entry in
                                    PolkaLibraryRow(entry: entry, wide: wide, marked: list.searched, choice: chosen.map { $0.contains(entry.url) },
                                                    text: text, open: { chosen == nil ? open(entry) : choose(entry) },
                                                    details: { details(entry) })
                                }
                            }
                        } header: {
                            PolkaLibraryGroupHeader(group: group, folded: folded.contains(group.id), text: text) { fold(group) }
                                .id(group.id)
                        }
                    }
                    footer.padding(.vertical, PolkaSpace.xxl)
                }
                .padding(.trailing, indexed ? PolkaSize.touchMin : 0)
            }
            .scrollDismissesKeyboard(.immediately)
            .accessibilityIdentifier("ml-library-list")
            .overlay(alignment: .trailing) {
                if indexed {
                    PolkaLibraryIndex(letters: list.letters, language: text.language, text: text) { letter in
                        let letters = list.letters
                        guard let at = LibraryShelf.target(letter, in: letters, locale: Locale(identifier: text.language)),
                              let group = list.groups.first(where: { $0.kind == .letter(letters[at]) }) else { return }
                        proxy.scrollTo(group.id, anchor: .top)
                    }
                }
            }
        }
    }

    /// «Пьеса», «Тональность · размер», «Теги», «Материалы», «Остановились» over the rows (canvas B-58).
    private var columns: some View {
        HStack(spacing: PolkaSpace.md) {
            if chosen != nil { Color.clear.frame(width: PolkaMeasure.iconLarge) }
            Text(text["polkaLibrary.column.piece"]).frame(maxWidth: .infinity, alignment: .leading)
            Text(text["polkaLibrary.column.key"]).frame(width: PolkaMeasure.libraryKeyColumn, alignment: .leading)
            Text(text["polkaLibrary.column.tags"]).frame(width: PolkaMeasure.libraryTagsColumn, alignment: .leading)
            Text(text["polkaLibrary.column.materials"]).frame(width: PolkaMeasure.libraryMaterialsColumn, alignment: .leading)
            Text(text["polkaLibrary.column.stopped"]).frame(width: PolkaMeasure.libraryStoppedColumn, alignment: .trailing)
        }
        .polkaText(PolkaType.small)
        .foregroundStyle(PolkaColor.textMuted)
        .padding(.horizontal, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
        // Over the rows' «Сведения о пьесе» button, nothing.
        .padding(.trailing, chosen == nil ? PolkaSize.touchMin : 0)
        .accessibilityHidden(true)
    }
}

/// A group's header: a letter in `title-item` over an `ink` rule (B-58), or a composer or a time with its count and a
/// chevron that folds it (B-60), on `paper`, staying at the list's top while its pieces scroll.
struct PolkaLibraryGroupHeader: View {
    let group: PolkaLibraryList.Group
    let folded: Bool
    let text: UIText
    let fold: () -> Void

    var body: some View {
        Group {
            if case .letter(let letter) = group.kind {
                Text(letter)
                    .polkaText(PolkaType.titleItem)
                    .padding(.horizontal, PolkaSpace.sm)
                    .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .bottomLeading)
                    .accessibilityAddTraits(.isHeader)
            } else {
                Button(action: fold) {
                    HStack(spacing: PolkaSpace.sm) {
                        PolkaIcon(folded ? .right : .down, size: PolkaMeasure.iconSmall)
                        Text(name).polkaText(PolkaType.titleItem).lineLimit(1)
                        Text(text.count("polkaLibrary.pieces", group.pieces.count))
                            .polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, PolkaSpace.xs)
                    .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.xs))
                .accessibilityLabel(text.format("polkaLibrary.group.spoken", name, text.count("polkaLibrary.pieces", group.pieces.count)))
                .accessibilityValue(text[folded ? "polkaLibrary.group.folded" : "polkaLibrary.group.open"])
                .accessibilityAddTraits(.isHeader)
            }
        }
        .foregroundStyle(PolkaColor.ink)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) {
            Rectangle().fill(PolkaColor.ink).frame(height: PolkaMeasure.controlBorderWidth)
        }
    }

    private var name: String {
        switch group.kind {
        case .letter(let letter): letter
        case .composer(let composer): composer ?? text["polkaLibrary.group.noComposer"]
        case .when(let when): text["polkaLibrary.group." + when.rawValue]
        }
    }
}
