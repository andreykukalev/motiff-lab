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

        /// The conversations read; none when there is no file or it is not read.
        var list: [AssistantChat] {
            if case .chats(let chats) = self { chats } else { [] }
        }
    }

    /// What is kept of the piece, after every write asked for before.
    func here(of piece: String) -> Here {
        ConversationFiles.queue.sync { kept(of: piece) }
    }

    /// The piece's conversations, newest first; none when there are none or the file cannot be read (`here` tells which).
    func chats(of piece: String) -> [AssistantChat] {
        here(of: piece).list
    }

    /// `here`, off the main thread.
    func read(_ piece: String) async -> Here {
        await withCheckedContinuation { answer in
            ConversationFiles.queue.async { answer.resume(returning: kept(of: piece)) }
        }
    }

    /// Changes the piece's conversations as they are kept by then, off the main thread, in the order asked for; empty ones
    /// are not kept. A damaged file is set aside first; over one that cannot be read now nothing is written.
    func change(_ piece: String, _ edit: @escaping @Sendable (inout [AssistantChat]) -> Void) {
        ConversationFiles.queue.async { write(piece, edit) }
    }

    static func ordered(_ chats: [AssistantChat]) -> [AssistantChat] {
        chats.sorted { $0.updated > $1.updated }
    }

    private func kept(of piece: String) -> Here {
        let file = files.file(of: piece)
        guard FileManager.default.fileExists(atPath: file.path) else { return .absent }
        guard let data = try? Data(contentsOf: file) else { return .unreadable }
        guard let chats = try? JSONDecoder().decode([AssistantChat].self, from: data) else { return .damaged }
        return .chats(Self.ordered(chats))
    }

    private func write(_ piece: String, _ edit: (inout [AssistantChat]) -> Void) {
        let file = files.file(of: piece)
        let here = kept(of: piece)
        if here == .unreadable { return }
        if here == .damaged, (try? FileManager.default.moveItem(at: file, to: files.newAside(of: piece))) == nil { return }
        var chats = here.list
        edit(&chats)
        guard let data = try? JSONEncoder().encode(Self.ordered(chats.filter { !$0.exchanges.isEmpty })) else { return }
        try? FileManager.default.createDirectory(at: files.folder, withIntermediateDirectories: true)
        try? data.write(to: file, options: [.atomic, .completeFileProtection])
    }
}
