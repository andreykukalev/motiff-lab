import Foundation

/// The full assistant's conversations, kept on this iPad by piece (brief 4.14.5; `ConversationFiles`), the newest first.
/// All of them stay until the musician deletes them or their piece (Andrei, 2026-12-22: «Молча ничего не пропадает»).
struct AssistantStore: Sendable {
    /// Read and written one after another, off the main thread, so a piece opened again reads what it wrote as it closed.
    private static let line = DispatchQueue(label: "motiff.conversations", qos: .userInitiated)

    let files: ConversationFiles

    static var standard: AssistantStore { AssistantStore(files: .standard) }

    /// The piece's conversations, newest first; none when there are none or the file cannot be read.
    func chats(of piece: String) -> [AssistantChat] {
        (try? kept(of: piece)) ?? []
    }

    /// The same, off the main thread, after what is still being written.
    func read(_ piece: String) async -> [AssistantChat] {
        await withCheckedContinuation { answer in
            Self.line.async { answer.resume(returning: chats(of: piece)) }
        }
    }

    /// Changes the piece's conversations as they are kept, off the main thread, in the order asked. A file that is there
    /// and cannot be read (the iPad locked meanwhile) is left as it is: written over, its conversations would be lost.
    func change(_ piece: String, _ edit: @escaping @Sendable (inout [AssistantChat]) -> Void) {
        Self.line.async {
            guard var chats = try? kept(of: piece) else { return }
            edit(&chats)
            keep(chats, of: piece)
        }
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

    private func kept(of piece: String) throws -> [AssistantChat] {
        let file = files.file(of: piece)
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        return Self.ordered(try JSONDecoder().decode([AssistantChat].self, from: Data(contentsOf: file)))
    }
}
