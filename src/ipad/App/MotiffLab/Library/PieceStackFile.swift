import Foundation

/// Where the stack is kept: `.Stack.json` (`LibraryFile.stackName`) in the environment's folder, beside the project files and hidden, so the Files
/// app does not show it. This iPad's alone: no project file, playlist or sync record holds it, and nothing sends it (whether
/// it goes to the musician's other iPads is Andrei's to decide). Written whole or not at all, only by `LibraryStack`.
@MainActor
struct PieceStackFile {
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
    func read() -> PieceStack? {
        guard exists else { return PieceStack() }
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let stack = try? JSONDecoder().decode(PieceStack.self, from: data) { return stack }
        let aside = url.deletingLastPathComponent().appendingPathComponent(Self.damagedName)
        try? FileManager.default.removeItem(at: aside)
        return (try? FileManager.default.moveItem(at: url, to: aside)) == nil ? nil : PieceStack()
    }

    func write(_ stack: PieceStack) -> Bool {
        guard let data = try? JSONEncoder().encode(stack), let text = String(data: data, encoding: .utf8) else { return false }
        return file.write(text)
    }
}
