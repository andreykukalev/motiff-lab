import Foundation

/// The full assistant's conversations, kept on this iPad by piece (brief 4.14.5; `ConversationFiles`), the newest first.
/// All of them stay until the musician deletes them or their piece (Andrei, 2026-12-22: «Молча ничего не пропадает»).
struct AssistantStore: Sendable {
    let files: ConversationFiles

    static var standard: AssistantStore { AssistantStore(files: .standard) }

    /// The piece's conversations, newest first; none when there are none or the file cannot be read.
    func chats(of piece: String) -> [AssistantChat] {
        guard let data = try? Data(contentsOf: files.file(of: piece)),
              let chats = try? JSONDecoder().decode([AssistantChat].self, from: data) else { return [] }
        return Self.ordered(chats)
    }

    /// Keeps the piece's conversations, newest first; empty ones are not kept.
    func keep(_ chats: [AssistantChat], of piece: String) {
        let kept = Self.ordered(chats.filter { !$0.exchanges.isEmpty })
        try? FileManager.default.createDirectory(at: files.folder, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(kept) else { return }
        try? data.write(to: files.file(of: piece), options: [.atomic, .completeFileProtection])
    }

    static func ordered(_ chats: [AssistantChat]) -> [AssistantChat] {
        chats.sorted { $0.updated > $1.updated }
    }
}
