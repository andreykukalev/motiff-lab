import SwiftUI

/// «Стопка» in the library (canvas SP-03): the pieces worked on now as rows of the library's sheet in the musician's order, which the
/// grip at a row's end changes, with the foot of the list under a piece's title (PolkaStackFoot). A piece taken off keeps its row while
/// the section shows (`PolkaStackShown`), so a second touch puts it back there.
struct PolkaLibraryStackSection: View {
    @ObservedObject var stack: LibraryStack
    @ObservedObject var library: LibraryModel
    let to: PolkaLibraryToStack
    let compact: Bool
    /// The room at its sides, its header's, and the strip's at its foot.
    let edge: CGFloat
    let foot: CGFloat
    /// The piece opened last.
    let open: URL?
    let openRow: PolkaLibraryOpenRow
    let act: (LibraryEntry) -> Void
    let more: (LibraryEntry) -> [PolkaAction]
    @State private var shown: PolkaStackShown
    @State private var kept = PolkaStackFoot.Kept()

    init(stack: LibraryStack, library: LibraryModel, to: PolkaLibraryToStack, compact: Bool, edge: CGFloat, foot: CGFloat, open: URL?,
         openRow: PolkaLibraryOpenRow, act: @escaping (LibraryEntry) -> Void, more: @escaping (LibraryEntry) -> [PolkaAction]) {
        self.stack = stack
        self.library = library
        self.to = to
        self.compact = compact
        self.edge = edge
        self.foot = foot
        self.open = open
        self.openRow = openRow
        self.act = act
        self.more = more
        _shown = State(initialValue: PolkaStackShown(stack: stack.rows))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if shown.rows.isEmpty {
                    PolkaLibraryNoneYet(line: to.text["polkaStack.empty"])
                } else {
                    PolkaStackRows(stack: stack, shown: $shown, text: to.text, done: { to.told($0) }, row: row)
                    PolkaStackFoot(stack: stack, library: library, text: to.text, kept: $kept) { words, _ in
                        if let words { to.tell(.ofStack(.words(words))) }
                    }
                }
            }
            .padding(.horizontal, edge)
            .padding(.bottom, PolkaSpace.xxl)
        }
        .contentMargins(.bottom, foot, for: .scrollContent)
        .accessibilityIdentifier("ml-library-stack")
        .onChange(of: stack.rows) { _, rows in shown.follow(rows) }
        .onChange(of: library.entries) { _, entries in shown.match(entries) }
    }

    private func row(_ entry: LibraryEntry, _ grip: AnyView?) -> some View {
        let isOpen = entry.url == open
        return PolkaLibraryRow(entry: entry, compact: compact,
                               place: PolkaLibraryRowPlace(first: entry.url == shown.rows.first?.url, last: entry.url == shown.rows.last?.url),
                               open: isOpen, sign: to.sign(of: entry, inOrderOf: shown.order), text: to.text, act: { act(entry) }, more: more(entry),
                               // The grip's room stays where a piece was taken off, for its row to stand.
                               end: grip ?? AnyView(Color.clear.frame(width: PolkaSize.toolGrip, height: PolkaSize.touchMin)))
            .modifier(PolkaLibraryRowInView(row: isOpen ? openRow : nil))
    }
}
