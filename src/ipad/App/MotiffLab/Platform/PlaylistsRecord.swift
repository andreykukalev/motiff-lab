import Foundation

/// The library's playlists file as the sync reads and writes it (version 1.7, p-3; docs/playlists-file.md): the library's
/// playlists record (`PlaylistsRecord`, p-4) keeps the file and implements this. The library makes its file (moving the
/// pieces' playlists in, `playlists.migrate`) before it gives it to a pass, so none here means the player has no
/// playlists on this iPad yet.
protocol PlaylistsFileStore: Sendable {
    /// The playlists file here and when it was last saved here; nil while there is none. Its text is exactly what the
    /// last `replace` wrote (or the library's own last save), byte for byte, since the pass compares it with the copy
    /// both sides last agreed on to tell whether it changed here.
    func current() async -> PlaylistsCopy?

    /// Writes `file` in place of `over`, the file `current` gave (nil: there was none), and only while that is still the
    /// one here, so an edit the player made while the pass ran is never written over; false when nothing was written.
    func replace(_ over: String?, with file: String) async -> Bool
}

/// The playlists file here, as `PlaylistsFileStore.current` gives it.
struct PlaylistsCopy: Equatable, Sendable {
    var file: String
    var saved: Date
}

/// One playlist of the library (v1.7 p-4, the score-reading spec section 6): its id, the name the player gave it and the
/// pieces they put on it, by project id, in their order. A piece not on this iPad (saved online only) stays on it.
struct ShelfPlaylist: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let pieces: [String]

    /// The playlists of a `playlists.*` answer, in the file's order.
    static func of(_ answer: [String: Any]) -> [ShelfPlaylist] {
        (answer["playlists"] as? [[String: Any]] ?? []).compactMap { row in
            guard let id = row["id"] as? String, let name = row["name"] as? String else { return nil }
            return ShelfPlaylist(id: id, name: name, pieces: row["pieces"] as? [String] ?? [])
        }
    }
}

/// What an edit of the playlists came to: done, with the playlists after it (and the playlist made or renamed); refused
/// because another playlist has the name (`taken`, the spec's «то же имя → предлагаем открыть существующий»); or not done
/// (the file is a later build's, damaged, or music-core refused the edit).
enum PlaylistsEdit: Equatable, Sendable {
    case done([ShelfPlaylist], id: String?)
    case taken(ShelfPlaylist)
    case failed
}

/// The library's playlists file on this iPad (v1.7 p-4; docs/playlists-file.md): `Playlists.json` beside the project
/// files of the environment's folder, one record per folder (`of`), written only here and only by music-core's
/// `playlists.*` answers, so every writer (the library's model, a folder import, a split into pieces, the sync pass) goes
/// through the main actor one at a time. The library's model owns what is shown and reads it again after each edit and
/// after a sync pass (`LibraryModel.reloadPlaylists`). It is the sync's `PlaylistsFileStore`.
@MainActor
final class PlaylistsRecord: PlaylistsFileStore {
    nonisolated static let fileName = "Playlists.json"
    private static var records: [String: PlaylistsRecord] = [:]

    let url: URL

    private init(url: URL) {
        self.url = url
    }

    /// The record of the project files in `folder`: one object per folder, so its edits never cross.
    static func of(_ folder: URL) -> PlaylistsRecord {
        let url = folder.appendingPathComponent(fileName)
        let key = url.standardizedFileURL.path
        if let record = records[key] { return record }
        let record = PlaylistsRecord(url: url)
        records[key] = record
        return record
    }

    var exists: Bool { FileManager.default.fileExists(atPath: url.path) }

    /// The file here and when it was saved; nil while there is none (or it cannot be read as text).
    func current() async -> PlaylistsCopy? {
        read()
    }

    /// Writes the sync's file in place of `over` while that is still the one here (nil: there was none).
    func replace(_ over: String?, with file: String) async -> Bool {
        guard read()?.file == over else { return false }
        return write(file)
    }

    func read() -> PlaylistsCopy? {
        guard let data = try? Data(contentsOf: url), let file = String(data: data, encoding: .utf8) else { return nil }
        let saved = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()
        return PlaylistsCopy(file: file, saved: saved)
    }

    /// The playlists here as music-core reads them, and whether they are a later build's (read-only); none while there is no
    /// file, nil when the file cannot be read.
    func playlists() async -> (playlists: [ShelfPlaylist], readOnly: Bool)? {
        guard let file = read()?.file else { return ([], false) }
        guard let answer = await PieceCore.answer(.playlists, ["file": file]) else { return nil }
        return (ShelfPlaylist.of(answer), answer["readOnly"] as? Bool ?? false)
    }

    /// Once, while there is no file: the pieces' playlists of earlier builds (`metadata.playlists`) moved into a new one
    /// (`playlists.migrate`), the pieces in the library's order; with none, an empty file, so it is done once. True when the
    /// file is here, made now or before.
    func migrate(_ pieces: [(id: String, playlists: [String])]) async -> Bool {
        guard !exists else { return true }
        let rows: [[String: Any]] = pieces.map { ["id": $0.id, "playlists": $0.playlists] }
        guard let answer = await PieceCore.answer(.playlistsMigrate, ["pieces": rows]), let file = answer["file"] as? String else { return false }
        // Made meanwhile by another writer: that one stands.
        return exists || write(file)
    }

    /// One edit (`playlists.create`, `.rename`, `.delete`, `.add`, `.remove`, `.move`, `.forget`, `.rekey`): music-core
    /// changes the file here and its answer is written in its place, only while the file is still the one it was given; a
    /// sync's file written meanwhile is edited again, so neither is lost. Nothing is edited before the pieces' playlists
    /// were moved in (`migrate`), so an edit never stands for the playlists of earlier builds.
    func edit(_ call: PieceCore.NoPiece, _ fields: [String: Any]) async -> PlaylistsEdit {
        guard exists else { return .failed }
        for _ in 0..<3 {
            let here = read()?.file
            var request = fields
            if let here { request["file"] = here }
            guard let answer = await PieceCore.answer(call, request), let file = answer["file"] as? String else { return .failed }
            let playlists = ShelfPlaylist.of(answer)
            if let taken = answer["taken"] as? String {
                return playlists.first { $0.id == taken }.map(PlaylistsEdit.taken) ?? .failed
            }
            guard read()?.file == here else { continue }
            guard file == here || write(file) else { return .failed }
            return .done(playlists, id: answer["id"] as? String)
        }
        return .failed
    }

    /// Puts pieces on the playlists named (a folder import's folders, a split's collection): each made at the end when the
    /// library has none of its name, the pieces added at its end in the order given.
    func put(_ pieces: [String], on names: [String]) async {
        guard !pieces.isEmpty else { return }
        for name in names {
            switch await edit(.playlistsCreate, ["name": name, "pieces": pieces]) {
            case .taken(let playlist): _ = await edit(.playlistsAdd, ["id": playlist.id, "pieces": pieces])
            case .done, .failed: break
            }
        }
    }

    private func write(_ file: String) -> Bool {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(file.utf8).write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
