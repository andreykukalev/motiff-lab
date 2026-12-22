import Foundation

/// The library's playlists file as the sync reads and writes it (version 1.7, p-3; docs/playlists-file.md): the library's
/// playlists record (`PlaylistsRecord`, p-4) keeps the file and implements this. None here means the player has no
/// playlists on this iPad yet; the pieces' playlists of earlier builds are moved into it whenever it is, before or after
/// a pass (`PlaylistsRecord.move`).
protocol PlaylistsFileStore: Sendable {
    /// The playlists file here and when it was last saved here; nil while there is none. Its text is exactly what the
    /// last `replace` wrote (or the library's own last save), byte for byte, since the pass compares it with the copy
    /// both sides last agreed on to tell whether it changed here.
    func current() async -> PlaylistsCopy?

    /// Writes `file` in place of `over`, the file `current` gave (nil: there was none), and only while that is still the
    /// one here, so an edit the player made while the pass ran is never written over, nor a file here that cannot be
    /// read; false when nothing was written.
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
/// `playlists.*` answers, so every writer (the library's model, a folder import, a split into pieces, the sync pass, a
/// piece that comes to the iPad) goes through the main actor one at a time. A file there that cannot be read (not text) is
/// damaged: it is never edited nor written over, by an edit or by the sync, so no playlist in it is lost. The library's
/// model owns what is shown and reads it again after each edit and after a sync pass (`LibraryModel.reloadPlaylists`). It
/// is the sync's `PlaylistsFileStore`.
@MainActor
final class PlaylistsRecord: PlaylistsFileStore {
    nonisolated static let fileName = "Playlists.json"
    /// The pieces whose playlists of earlier builds this iPad moved into the file (`move`), by project id: hidden beside it,
    /// so the Files app does not show it.
    nonisolated static let movedName = ".Playlists-moved.json"
    private static var records: [String: PlaylistsRecord] = [:]

    private let file: LibraryFile
    /// How music-core answers a call; a test puts a step of its own before it.
    var core: (PieceCore.NoPiece, [String: Any]) async -> [String: Any]? = PieceCore.answer

    var url: URL { file.url }
    private var movedURL: URL { url.deletingLastPathComponent().appendingPathComponent(Self.movedName) }

    private init(url: URL) {
        file = LibraryFile(url: url)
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

    /// The file here and when it was saved; nil while there is none or it cannot be read.
    func current() async -> PlaylistsCopy? {
        if case .file(let text, let saved) = file.here() { return PlaylistsCopy(file: text, saved: saved) }
        return nil
    }

    /// Writes the sync's file in place of `over` while that is still the one here (nil: there was none); never over a file
    /// that cannot be read.
    func replace(_ over: String?, with file: String) async -> Bool {
        self.file.holds(over) && self.file.write(file)
    }

    /// The playlists here as music-core reads them, and whether they are a later build's (read-only); none while there is no
    /// file, nil when the file cannot be read (damaged).
    func playlists() async -> (playlists: [ShelfPlaylist], readOnly: Bool)? {
        switch file.here() {
        case .absent: return ([], false)
        case .unreadable: return nil
        case .file(let text, _):
            guard let answer = await core(.playlists, ["file": text]) else { return nil }
            return (ShelfPlaylist.of(answer), answer["readOnly"] as? Bool ?? false)
        }
    }

    /// The pieces' playlists of earlier builds (`metadata.playlists`) moved in (`playlists.migrate`), each piece once on this
    /// iPad: the first time every piece of the library in its order, then each that comes later still naming them (a copy
    /// the sync fetched, «Получить здесь», a file that could not be read before), at the end of a playlist of its name
    /// (the lead's decision 23 as review 1 revised it). A piece moved before, under its id or one it had before
    /// (`formerIds`, a copy merged into another), is passed by, so one the player took off a playlist is not put back.
    /// False when they could not be moved (the file is damaged or a later build's): the caller keeps the names in the
    /// piece, for the next time.
    @discardableResult
    func move(_ pieces: [(id: String, formerIds: [String], playlists: [String])]) async -> Bool {
        let moved = movedPieces()
        let new = pieces.filter { piece in !piece.playlists.isEmpty && !([piece.id] + piece.formerIds).contains(where: moved.contains) }
        // A piece known by an id it had before is moved under its id now too.
        let known = pieces.filter { piece in piece.formerIds.contains(where: moved.contains) && !moved.contains(piece.id) }.map(\.id)
        guard !new.isEmpty else {
            if !known.isEmpty { saveMoved(moved.union(known)) }
            return true
        }
        let rows: [[String: Any]] = new.map { ["id": $0.id, "playlists": $0.playlists] }
        guard case .done = await change(.playlistsMigrate, ["pieces": rows]) else { return false }
        // Read again after the wait: another move meanwhile kept its own.
        saveMoved(movedPieces().union(new.map(\.id)).union(known))
        return true
    }

    /// One edit (`playlists.create`, `.rename`, `.delete`, `.add`, `.remove`, `.move`, `.forget`, `.rekey`).
    func edit(_ call: PieceCore.NoPiece, _ fields: [String: Any]) async -> PlaylistsEdit {
        await change(call, fields)
    }

    /// Puts pieces on the playlists named (a folder import's folders, a split's collection): each made at the end when the
    /// library has none of its name, the pieces added at its end in the order given; the file is made when there is none.
    /// False when one could not be (the file is damaged or a later build's), for the caller to say so.
    func put(_ pieces: [String], on names: [String]) async -> Bool {
        guard !pieces.isEmpty else { return true }
        var all = true
        for name in names {
            var done = await edit(.playlistsCreate, ["name": name, "pieces": pieces])
            if case .taken(let playlist) = done { done = await edit(.playlistsAdd, ["id": playlist.id, "pieces": pieces]) }
            if case .failed = done { all = false }
        }
        return all
    }

    /// One change by music-core of the file here (`LibraryFile.change`); a name another playlist has (`taken`) writes
    /// nothing.
    private func change(_ call: PieceCore.NoPiece, _ fields: [String: Any]) async -> PlaylistsEdit {
        guard let answer = await file.change(fields, writes: { !($0["taken"] is String) }, by: { await core(call, $0) }) else { return .failed }
        let playlists = ShelfPlaylist.of(answer)
        if let taken = answer["taken"] as? String {
            return playlists.first { $0.id == taken }.map(PlaylistsEdit.taken) ?? .failed
        }
        return .done(playlists, id: answer["id"] as? String)
    }

    private func movedPieces() -> Set<String> {
        guard let data = try? Data(contentsOf: movedURL), let ids = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return Set(ids)
    }

    private func saveMoved(_ ids: Set<String>) {
        if let data = try? JSONEncoder().encode(ids.sorted()) { try? data.write(to: movedURL, options: .atomic) }
    }
}
