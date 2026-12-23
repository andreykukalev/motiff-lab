import Foundation

/// The full assistant's conversations, kept on this iPad by piece (brief 4.14.5; `ConversationFiles`), the newest first.
/// All of them stay until the musician deletes them or their piece (Andrei, 2026-12-22: «Молча ничего не пропадает»): a
/// file that cannot be read is never written over, as with the library's own files (`LibraryFile`).
struct AssistantStore: Sendable {
    let files: ConversationFiles

    static var standard: AssistantStore { AssistantStore(files: .standard) }

    /// What is here: no file, its conversations, a file that is there but cannot be read now (the iPad is locked), or one
    /// whose contents are no conversations (damaged, or a later build's).
    enum Here: Equatable {
        case absent
        case chats([AssistantChat])
        case unreadable
        case damaged
    }

    /// What is kept of the piece, after every write asked for before.
    func here(of piece: String) -> Here {
        ConversationFiles.queue.sync { read(piece) }
    }

    /// The piece's conversations, newest first; none when there are none or the file cannot be read (`here` tells which).
    func chats(of piece: String) -> [AssistantChat] {
        if case .chats(let chats) = here(of: piece) { return chats }
        return []
    }

    /// Keeps these conversations of the piece beside its others, each in the place of the one it was; empty ones are not
    /// kept. Written off the main thread, in the order asked for. A damaged file is set aside first; over one that cannot
    /// be read now nothing is written.
    func keep(_ chats: [AssistantChat], of piece: String) {
        ConversationFiles.queue.async { write(chats, of: piece) }
    }

    static func ordered(_ chats: [AssistantChat]) -> [AssistantChat] {
        chats.sorted { $0.updated > $1.updated }
    }

    private func read(_ piece: String) -> Here {
        let file = files.file(of: piece)
        guard FileManager.default.fileExists(atPath: file.path) else { return .absent }
        guard let data = try? Data(contentsOf: file) else { return .unreadable }
        guard let chats = try? JSONDecoder().decode([AssistantChat].self, from: data) else { return .damaged }
        return .chats(Self.ordered(chats))
    }

    private func write(_ chats: [AssistantChat], of piece: String) {
        let file = files.file(of: piece)
        var others: [AssistantChat] = []
        switch read(piece) {
        case .absent: break
        case .chats(let kept): others = kept.filter { old in !chats.contains { $0.id == old.id } }
        case .unreadable: return
        case .damaged: guard (try? FileManager.default.moveItem(at: file, to: files.newAside(of: piece))) != nil else { return }
        }
        let kept = Self.ordered(others + chats.filter { !$0.exchanges.isEmpty })
        guard let data = try? JSONEncoder().encode(kept) else { return }
        try? FileManager.default.createDirectory(at: files.folder, withIntermediateDirectories: true)
        try? data.write(to: file, options: [.atomic, .completeFileProtection])
    }
}
