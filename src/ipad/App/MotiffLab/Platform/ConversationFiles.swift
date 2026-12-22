import Foundation

/// Where a piece's conversations with the assistant are kept on this iPad (brief 4.14.5): one file a piece, never in the
/// project file and never online. What is in a file is `AssistantStore`'s; here is only where it is and that it goes with
/// its piece.
struct ConversationFiles: Sendable {
    let folder: URL

    static var standard: ConversationFiles {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return ConversationFiles(folder: support.appendingPathComponent("Assistant", isDirectory: true))
    }

    /// The piece's file: its key with nothing but letters, digits, dot, dash and underscore.
    func file(of piece: String) -> URL {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
        let name = String(piece.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
        return folder.appendingPathComponent((name.isEmpty ? "piece" : name) + ".json")
    }

    /// Every conversation of a piece that was deleted goes with it.
    func removeAll(of piece: String) {
        try? FileManager.default.removeItem(at: file(of: piece))
    }
}
