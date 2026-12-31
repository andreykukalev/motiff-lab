import SwiftUI

/// The pieces of the library in their sheets (kit rules, «Библиотека: плотный список»; canvas L2-01…L2-05, IN-42): a lazy
/// list of rows (PolkaLibraryRow), so hundreds of pieces scroll without making a row out of sight; one sheet, or one for
/// each composer or date under its name; the letters beside it lead to a letter without scrolling the whole list, the
/// letter of the piece at the top marked. Under the pieces, `footer` (the pieces the app carries, while the library is
/// small). While pieces are chosen («Выбрать», `chosen` not nil) a tap on a row ticks it instead of opening it. `open` is
/// the piece opened last.
struct PolkaLibraryPieces<Footer: View>: View {
    let list: PolkaLibraryList
    let compact: Bool
    /// The room at the list's sides, its header's.
    let edge: CGFloat
    let text: UIText
    let open: URL?
    let act: (LibraryEntry) -> Void
    /// What a row's «⋯» offers for its piece.
    let more: (LibraryEntry) -> [PolkaAction]
    var chosen: Set<URL>?
    /// The rows offer «Прочитать ноты» (`PolkaLibraryBrowser.offersReading`).
    var reads = false
    /// The stack's sign of a piece's row.
    let sign: (LibraryEntry) -> PolkaStackSign
    @ViewBuilder let footer: Footer
    /// The piece at the list's top, which only the index reads (docs/performance.md: no reader in a row).
    @State private var top = PolkaLibraryListTop()

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(list.groups) { group in
                        PolkaLibraryColumnHeads(group: name(of: group).map { ($0, text.count("polkaLibrary.pieces", group.pieces.count)) },
                                                first: text["polkaLibrary.column.piece"],
                                                columns: group.id == list.groups.first?.id ? PolkaLibraryColumnHeads.ofPieces(compact: compact, reads: reads, text: text) : [],
                                                lead: chosen == nil ? PolkaSize.stackSign : PolkaSpace.lg,
                                                side: reads && !compact && chosen == nil ? PolkaLibraryReadButton.side : PolkaSize.touchMin + PolkaSpace.xxs)
                        ForEach(group.pieces) { row($0, in: group) }
                    }
                    footer.padding(.top, PolkaSpace.xxl)
                }
                .scrollTargetLayout()
                .padding(.leading, edge)
                .padding(.trailing, list.index.isEmpty ? edge : PolkaSize.touchMin)
                .padding(.bottom, PolkaSpace.xxl)
            }
            // A group's name at the top is no piece: the one before it stays the letter's.
            .scrollPosition(id: Binding(get: { top.piece }, set: { if let piece = $0 { top.piece = piece } }), anchor: .top)
            .contentMargins(.bottom, open == nil ? 0 : PolkaSize.libraryOpenBar, for: .scrollContent)
            .scrollDismissesKeyboard(.immediately)
            .accessibilityIdentifier("ml-library-list")
            .overlay(alignment: .trailing) {
                if !list.index.isEmpty {
                    PolkaLibraryIndex(list: list, top: top, text: text) { proxy.scrollTo($0.first, anchor: .top) }
                        .padding(.bottom, open == nil ? 0 : PolkaSize.libraryOpenBar)
                }
            }
        }
    }

    private func row(_ entry: LibraryEntry, in group: PolkaLibraryList.Group) -> some View {
        PolkaLibraryRow(entry: entry, compact: compact,
                        place: PolkaLibraryRowPlace(first: entry.url == group.pieces.first?.url, last: entry.url == group.pieces.last?.url),
                        open: entry.url == open, marked: list.searched, choice: chosen.map { $0.contains(entry.url) },
                        reads: reads, sign: sign(entry), text: text, act: { act(entry) }, more: more(entry))
            .id(entry.url)
    }

    /// The group's name; nil for the one sheet.
    private func name(of group: PolkaLibraryList.Group) -> String? {
        switch group.kind {
        case .composer(let composer): composer ?? text["polkaLibrary.group.noComposer"]
        case .when(let when): text["polkaLibrary.group." + when.rawValue]
        case .all: nil
        }
    }
}

/// The piece at the list's top, written as the list scrolls and read by the index alone.
@MainActor
final class PolkaLibraryListTop: ObservableObject {
    @Published var piece: URL?
}
