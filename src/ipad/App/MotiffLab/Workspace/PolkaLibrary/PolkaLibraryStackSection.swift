import SwiftUI

/// «Стопка» in the library (canvas SP-03): the pieces worked on now as rows of the library's sheet in the musician's order, which the
/// grip at a row's end changes. What is done with the whole stack stands over it (`PolkaLibraryStackTools`).
struct PolkaLibraryStackSection: View {
    @ObservedObject var stack: LibraryStack
    let to: PolkaLibraryToStack
    let compact: Bool
    /// The room at its sides, its header's, and the strip's at its foot.
    let edge: CGFloat
    let foot: CGFloat
    /// The piece opened last.
    let open: URL?
    let act: (LibraryEntry) -> Void
    let more: (LibraryEntry) -> [PolkaAction]
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if stack.rows.isEmpty {
                    PolkaLibraryNoneYet(line: to.text["polkaStack.empty"])
                } else {
                    PolkaStackRows(stack: stack, text: to.text, done: { to.told($0) }, row: row)
                }
            }
            .padding(.horizontal, edge)
            .padding(.bottom, PolkaSpace.xxl)
            .animation(still ? nil : PolkaStackFlight.move, value: stack.rows.map(\.url))
        }
        .contentMargins(.bottom, foot, for: .scrollContent)
        .accessibilityIdentifier("ml-library-stack")
        .modifier(PolkaStackAsked())
        .onAppear(perform: stack.settle)
        .onDisappear(perform: stack.settle)
    }

    private func row(_ entry: LibraryEntry, _ grip: AnyView) -> some View {
        PolkaLibraryRow(entry: entry, compact: compact,
                        place: PolkaLibraryRowPlace(first: entry.url == stack.rows.first?.url, last: entry.url == stack.rows.last?.url),
                        open: entry.url == open, sign: to.sign(of: entry), text: to.text, act: { act(entry) }, more: more(entry), end: grip)
    }
}

/// «•••» and «Очистить» beside the title of «Стопка» (canvas SP-03); what was not done is the library's notice.
struct PolkaLibraryStackTools: View {
    let to: PolkaLibraryToStack
    let library: LibraryModel

    var body: some View {
        PolkaStackTools(stack: to.stack, library: library, text: to.text) { words, _ in
            if let words { to.tell(.ofStack(.words(words))) }
        }
        .foregroundStyle(PolkaColor.ink)
    }
}
