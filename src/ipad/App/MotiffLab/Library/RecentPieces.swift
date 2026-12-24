import Foundation

/// A piece opened on this iPad (spec library-on-call §1, §3): its project file's name in the environment's folder, when it
/// was opened, and whether it was shown as its PDF, so the app opens it again in the view it was left in.
struct RecentPiece: Codable, Equatable, Sendable {
    let file: String
    var opened: Date
    var pdf: Bool
}

/// One card of «Продолжить»: a piece on the shelf and when it was opened last on this iPad.
struct ContinueItem: Identifiable, Equatable, Sendable {
    let entry: LibraryEntry
    let opened: Date

    var id: URL { entry.url }
}

/// The pieces opened last on this iPad, the last first (spec library-on-call §1 and §3, the lead's decisions 2 and 3): the
/// piece the app opens on at launch and the cards of «Продолжить». Kept in the device's settings, one list for each
/// environment's folder (Main's Documents, Test's Documents/Test), never in a project file and never online. A piece the
/// player deletes leaves it (`LibraryModel.delete`); one whose file has gone otherwise (synced away, cleared) is dropped as
/// the library reads its folder (`LibraryModel.reload`).
enum RecentPieces {
    /// How many are kept: «Продолжить» shows `shown` besides the piece open.
    static let kept = 9
    /// How many cards «Продолжить» shows at most.
    static let shown = 8

    /// The device's key for the list of the environment's folder.
    static func key(_ folder: URL) -> String {
        "motiff.recentPieces." + folder.lastPathComponent
    }

    static func load(_ folder: URL, from defaults: UserDefaults) -> [RecentPiece] {
        guard let data = defaults.data(forKey: key(folder)) else { return [] }
        // A list that cannot be read is no list: the app opens on «Вся библиотека» once, as with nothing opened yet.
        return (try? JSONDecoder().decode([RecentPiece].self, from: data)) ?? []
    }

    static func save(_ list: [RecentPiece], _ folder: URL, to defaults: UserDefaults) {
        defaults.set(try? JSONEncoder().encode(list), forKey: key(folder))
    }

    /// The list with the piece in `file` opened now, first, and none of it further down; at most `kept`.
    static func opening(_ file: String, pdf: Bool, at date: Date, in list: [RecentPiece]) -> [RecentPiece] {
        Array(([RecentPiece(file: file, opened: date, pdf: pdf)] + list.filter { $0.file != file }).prefix(kept))
    }

    /// When the piece in `file` was opened last on this iPad; nil when it is not in the list. Known from the moment it
    /// opens, while its own file says so only once its screen has gone and the file is written (E-library-7).
    static func opened(_ file: URL, in list: [RecentPiece]) -> Date? {
        list.first { $0.file == file.lastPathComponent }?.opened
    }

    /// The pieces of the list whose file is still among `files`.
    static func existing(_ list: [RecentPiece], files: Set<String>) -> [RecentPiece] {
        list.filter { files.contains($0.file) }
    }

    /// «Продолжить»: the pieces of the list on the shelf, the last opened first, without the piece `open` now (the panel
    /// shows it under the notes), at most `shown`.
    static func continuing(_ list: [RecentPiece], entries: [LibraryEntry], open: URL?) -> [ContinueItem] {
        let byName = Dictionary(entries.map { ($0.url.lastPathComponent, $0) }, uniquingKeysWith: { first, _ in first })
        let items = list.compactMap { recent in
            byName[recent.file].flatMap { entry in entry.url.lastPathComponent == open?.lastPathComponent ? nil : ContinueItem(entry: entry, opened: recent.opened) }
        }
        return Array(items.prefix(shown))
    }
}
