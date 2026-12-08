import Foundation

/// The piece's memo in one line on its «Продолжить» card, «ля минор · 3/8 · Am E C» (v1.15 plan item 3, the lead's decision
/// 6): written on this iPad whenever the piece's map is read (`ScoreWorkspace.mapRead`), kept in the device's settings for
/// each environment's folder, as `RecentPieces`, never in a project file and never online. Under it the path's line,
/// «Середина раздела A: разбирали, как сыграть. Дальше — понять» (v1.16, `Kind.path`), written as the piece closes
/// (`ScoreWorkspace.keepPathLine`). A piece the player deletes, or whose file has gone, takes its lines with it (`LibraryModel`).
enum PieceMemoLines {
    /// Which line: the memo's (v1.15) or the path's (v1.16).
    enum Kind {
        case memo, path
    }

    /// Where a line is kept among a piece's: the memo's by its language alone, as 1.15 kept it; the path's as "path:ru".
    private static func slot(_ language: String, _ kind: Kind) -> String {
        kind == .memo ? language : "path:" + language
    }

    /// The device's key for the lines of the environment's folder, by file name.
    static func key(_ folder: URL) -> String {
        "motiff.pieceMemos." + folder.lastPathComponent
    }

    /// Keeps `line`, in `language`, for the project file `file`, in place of the one before; an empty line keeps none. The
    /// line is kept in each interface language, so the card follows a language switch without reading the map again.
    static func keep(_ line: String, language: String, for file: URL, kind: Kind = .memo, in defaults: UserDefaults = .standard) {
        let key = key(file.deletingLastPathComponent())
        var lines = defaults.dictionary(forKey: key) as? [String: [String: String]] ?? [:]
        var piece = lines[file.lastPathComponent] ?? [:]
        let slot = slot(language, kind)
        guard piece[slot] != line else { return }
        piece[slot] = line.isEmpty ? nil : line
        lines[file.lastPathComponent] = piece.isEmpty ? nil : piece
        defaults.set(lines, forKey: key)
    }

    /// The line kept in `language` for the project file `file`, or nil before its map was read (or, for the path's, before
    /// it closed with a place worked at) on this iPad.
    static func line(for file: URL, language: String, kind: Kind = .memo, in defaults: UserDefaults = .standard) -> String? {
        (defaults.dictionary(forKey: key(file.deletingLastPathComponent())) as? [String: [String: String]])?[file.lastPathComponent]?[slot(language, kind)]
    }

    /// Forgets the lines of the files `files` of `folder` (deleted, or gone).
    static func forget(_ files: Set<String>, folder: URL, in defaults: UserDefaults = .standard) {
        let key = key(folder)
        guard var lines = defaults.dictionary(forKey: key) as? [String: [String: String]], !files.isDisjoint(with: lines.keys) else { return }
        for file in files { lines[file] = nil }
        defaults.set(lines, forKey: key)
    }
}
