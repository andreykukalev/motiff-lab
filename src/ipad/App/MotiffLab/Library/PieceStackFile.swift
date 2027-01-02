import Foundation

/// Where the stack is kept: `.Stack.json` (`LibraryFile.stackName`) in the environment's folder, beside the project files and hidden, so the Files
/// app does not show it, with what it carries for the musician's other iPads (`StackSharing`, 0054), so a change and its time
/// are written together. Written whole or not at all, only by `LibraryStack`.
@MainActor
struct PieceStackFile {
    /// What the file holds: the stack's own fields, as builds before 1.39 wrote it, and "sharing" beside them.
    struct Kept: Codable, Equatable {
        var stack = PieceStack()
        var sharing = StackSharing()

        private enum CodingKeys: String, CodingKey { case sharing }

        init(stack: PieceStack = PieceStack(), sharing: StackSharing = StackSharing()) {
            (self.stack, self.sharing) = (stack, sharing)
        }

        init(from decoder: Decoder) throws {
            stack = try PieceStack(from: decoder)
            // One that cannot be read is none: the stack then meets the one online anew, and nothing is lost.
            sharing = (try? decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(StackSharing.self, forKey: .sharing)) ?? StackSharing()
        }

        func encode(to encoder: Encoder) throws {
            try stack.encode(to: encoder)
            var fields = encoder.container(keyedBy: CodingKeys.self)
            try fields.encode(sharing, forKey: .sharing)
        }
    }

    /// Where a file that is no stack was put aside.
    nonisolated static let damagedName = ".Stack-damaged.json"

    private let file: LibraryFile

    init(folder: URL) {
        file = LibraryFile(url: folder.appendingPathComponent(LibraryFile.stackName, isDirectory: false))
    }

    var url: URL { file.url }

    var exists: Bool { FileManager.default.fileExists(atPath: url.path) }

    /// The stack kept here, an empty one while there is none; nil when the file cannot be read now, and nothing may be
    /// written over it. A file that was read and is no stack is put aside, never written over, and the stack starts anew.
    func read() -> Kept? {
        guard exists else { return Kept() }
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let kept = try? JSONDecoder().decode(Kept.self, from: data) { return kept }
        let aside = url.deletingLastPathComponent().appendingPathComponent(Self.damagedName)
        try? FileManager.default.removeItem(at: aside)
        return (try? FileManager.default.moveItem(at: url, to: aside)) == nil ? nil : Kept()
    }

    func write(_ kept: Kept) -> Bool {
        guard let data = try? JSONEncoder().encode(kept), let text = String(data: data, encoding: .utf8) else { return false }
        return file.write(text)
    }
}
