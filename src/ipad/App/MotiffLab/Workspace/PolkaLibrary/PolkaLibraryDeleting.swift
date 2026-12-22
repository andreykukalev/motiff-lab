import SwiftUI

/// What goes with the pieces the library is asked to delete, said whole before it happens (brief 4.1.15, 6.8.7; B-141).
struct PolkaLibraryDeletion: Equatable {
    let pieces: [URL]
    let entries: [LibraryEntry]

    /// The projects whose conversations go: those no other file of the library holds, as `LibraryModel.delete` leaves them.
    var projects: [String] {
        let going = Set(pieces)
        let staying = Set(entries.filter { !going.contains($0.url) }.compactMap(\.project))
        return Set(entries.filter { going.contains($0.url) }.compactMap(\.project)).subtracting(staying).sorted()
    }

    func title(_ text: UIText) -> String {
        pieces.count == 1 ? text["polkaLibrary.delete.title"] : text.format("polkaLibrary.delete.titleSeveral", text.count("polkaLibrary.pieces", pieces.count))
    }

    /// The piece and everything made in it, its copy online unless it was changed on another device, and its conversations
    /// with the assistant where it has any (Andrei, 2026-12-22: a line with zero is not shown).
    func line(_ text: UIText, conversations: Int) -> String {
        let one = pieces.count == 1 ? pieces.first : nil
        let goes = one.map { piece in
            text.format("polkaLibrary.delete.line", entries.first { $0.url == piece }?.title ?? ProjectFiles.title(of: piece.lastPathComponent))
        } ?? text["polkaLibrary.delete.lineSeveral"]
        guard conversations > 0 else { return goes }
        return goes + "\n\n" + text.format(one == nil ? "polkaLibrary.delete.conversationsSeveral" : "polkaLibrary.delete.conversations", String(conversations))
    }
}

/// The confirmation of a deletion (B-141), shown once this iPad's conversations about the pieces are counted.
struct PolkaLibraryDeleteDialog: View {
    let deletion: PolkaLibraryDeletion
    let text: UIText
    let confirm: () -> Void
    let close: () -> Void
    @State private var conversations: Int?

    init(pieces: [URL], entries: [LibraryEntry], text: UIText, confirm: @escaping () -> Void, close: @escaping () -> Void) {
        deletion = PolkaLibraryDeletion(pieces: pieces, entries: entries)
        self.text = text
        self.confirm = confirm
        self.close = close
    }

    var body: some View {
        if let conversations {
            PolkaLibraryConfirm(title: deletion.title(text), line: deletion.line(text, conversations: conversations),
                                action: text[deletion.pieces.count == 1 ? "polkaLibrary.delete.one" : "polkaLibrary.delete.several"],
                                text: text, confirm: confirm, close: close)
        } else {
            Color.clear.task {
                let (projects, store) = (deletion.projects, AssistantStore.standard)
                conversations = await Task.detached { projects.reduce(0) { $0 + store.chats(of: $1).count } }.value
            }
        }
    }
}
