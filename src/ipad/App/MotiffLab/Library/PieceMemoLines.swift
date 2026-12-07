import Foundation

/// The piece's memo in one line on its «Продолжить» card, «ля минор · 3/8 · Am E C» (v1.15 plan item 3, the lead's decision
/// 6): written on this iPad whenever the piece's map is read (`ScoreWorkspace.mapRead`), kept in the device's settings for
/// each environment's folder, as `RecentPieces`, never in a project file and never online. A piece the player deletes, or
/// whose file has gone, takes its line with it (`LibraryModel`).
enum PieceMemoLines {
    /// The device's key for the lines of the environment's folder, by file name.
    static func key(_ folder: URL) -> String {
        "motiff.pieceMemos." + folder.lastPathComponent
    }

    /// Keeps `line` for the project file `file`, in place of the one before; an empty line keeps none.
    static func keep(_ line: String, for file: URL, in defaults: UserDefaults = .standard) {
        let key = key(file.deletingLastPathComponent())
        var lines = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
        guard lines[file.lastPathComponent] != line else { return }
        lines[file.lastPathComponent] = line.isEmpty ? nil : line
        defaults.set(lines, forKey: key)
    }

    /// The line kept for the project file `file`, or nil before its map was read on this iPad.
    static func line(for file: URL, in defaults: UserDefaults = .standard) -> String? {
        (defaults.dictionary(forKey: key(file.deletingLastPathComponent())) as? [String: String])?[file.lastPathComponent]
    }

    /// Forgets the lines of the files `files` of `folder` (deleted, or gone).
    static func forget(_ files: Set<String>, folder: URL, in defaults: UserDefaults = .standard) {
        let key = key(folder)
        guard var lines = defaults.dictionary(forKey: key) as? [String: String], !files.isDisjoint(with: lines.keys) else { return }
        for file in files { lines[file] = nil }
        defaults.set(lines, forKey: key)
    }
}
