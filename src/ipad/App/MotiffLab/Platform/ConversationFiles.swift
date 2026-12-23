import Foundation

/// Where a piece's conversations with the assistant are kept on this iPad (brief 4.14.5): one file a piece, never in the
/// project file and never online. What is in a file is `AssistantStore`'s; here is only where it is, the order it is read
/// and written in, and that it goes with its piece.
struct ConversationFiles: Sendable {
    /// Every read, write and deletion of the conversations, one at a time in the order asked for, off the main thread.
    static let queue = DispatchQueue(label: "motiff.conversations", qos: .userInitiated)

    let folder: URL

    static var standard: ConversationFiles {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return ConversationFiles(folder: support.appendingPathComponent("Assistant", isDirectory: true))
    }

    /// The piece's file.
    func file(of piece: String) -> URL {
        folder.appendingPathComponent(name(of: piece) + ".json")
    }

    /// A new name beside the piece's file for one that cannot be decoded: kept, never written over.
    func newAside(of piece: String) -> URL {
        folder.appendingPathComponent(aside(of: piece) + UUID().uuidString + ".json")
    }

    /// Every conversation of a piece that was deleted goes with it, a file set aside too.
    func removeAll(of piece: String) {
        Self.queue.sync {
            try? FileManager.default.removeItem(at: file(of: piece))
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.lastPathComponent.hasPrefix(aside(of: piece)) {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    /// The piece's key with nothing but letters, digits, dot, dash and underscore.
    private func name(of piece: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
        let name = String(piece.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
        return name.isEmpty ? "piece" : name
    }

    /// How the names of the piece's files set aside begin; no piece's key holds "~".
    private func aside(of piece: String) -> String {
        name(of: piece) + "~"
    }
}
