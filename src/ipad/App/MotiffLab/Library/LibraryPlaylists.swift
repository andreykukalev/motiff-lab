import Foundation

/// The library's playlists, edited (v1.7 p-4; the score-reading spec section 6): «Новый плейлист» on the Playlists tab
/// (a name another playlist has offers that one instead), «Добавить пьесы» and «В плейлист…» for several pieces at once,
/// the player's own order by dragging, «Переименовать» and «Удалить плейлист» (its pieces stay), «Убрать из плейлиста»,
/// and the properties' checkmarks. Each edit goes through music-core (`playlists.*`) into the playlists file
/// (`PlaylistsRecord`), and the model shows what music-core answers; nothing is changed unless the file is readable
/// (E-playlists-6: not a later build's, not damaged).
extension LibraryModel {
    /// The playlists can be changed here: the file was read and is this build's (or there is none yet).
    var playlistsEditable: Bool { playlistsFile == .readable }

    /// Makes a playlist at the end of the file, empty or with the pieces given, in their order.
    func createPlaylist(_ name: String, with pieces: [URL] = []) async -> PlaylistsEdit {
        guard playlistsEditable, LibraryShelf.clean(name) != nil else { return .failed }
        return await edit(.playlistsCreate, ["name": name, "pieces": ids(pieces)])
    }

    func renamePlaylist(_ id: String, to name: String) async -> PlaylistsEdit {
        guard playlistsEditable, LibraryShelf.clean(name) != nil else { return .failed }
        return await edit(.playlistsRename, ["id": id, "name": name])
    }

    /// The playlist goes; its pieces stay in the library and on the other playlists.
    func deletePlaylist(_ id: String) async -> PlaylistsEdit {
        await edit(.playlistsDelete, ["id": id])
    }

    /// The pieces go at the end of the playlist in the order given; one already on it stays where it is.
    func addToPlaylist(_ id: String, _ pieces: [URL]) async -> PlaylistsEdit {
        await edit(.playlistsAdd, ["id": id, "pieces": ids(pieces)])
    }

    /// The pieces come off the playlist; they stay in the library and on the others.
    func removeFromPlaylist(_ id: String, _ pieces: [URL]) async -> PlaylistsEdit {
        await edit(.playlistsRemove, ["id": id, "pieces": ids(pieces)])
    }

    /// The pieces dragged go, in the order given, before the piece they were dropped on, or to the end.
    func movePieces(_ pieces: [URL], in id: String, before: URL?) async -> PlaylistsEdit {
        var fields: [String: Any] = ["id": id, "pieces": ids(pieces)]
        if let before, let piece = summaries[before]?.id { fields["before"] = piece }
        return await edit(.playlistsMove, fields)
    }

    /// The properties' checkmarks: the piece goes on the playlists ticked (by name, whatever the letter case; a name the
    /// library has none of makes one) and comes off the others; false when an edit was not done.
    func keepPlaylists(of piece: URL, _ names: [String]) async -> Bool {
        guard let id = summaries[piece]?.id else { return names.isEmpty }
        let wanted = names.compactMap(LibraryShelf.clean)
        func ticked(_ name: String) -> Bool { wanted.contains { $0.caseInsensitiveCompare(name) == .orderedSame } }
        var done = true
        for playlist in shelfPlaylists where ticked(playlist.name) != playlist.pieces.contains(id) {
            let change: PlaylistsEdit
            if ticked(playlist.name) {
                change = await addToPlaylist(playlist.id, [piece])
            } else {
                change = await removeFromPlaylist(playlist.id, [piece])
            }
            if case .failed = change { done = false }
        }
        for name in wanted where !shelfPlaylists.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            let made = await createPlaylist(name, with: [piece])
            if case .failed = made { done = false }
        }
        return done
    }

    /// Shows a playlist on its tab, in the player's order.
    func openPlaylist(_ id: String) {
        guard let playlist = shelfPlaylists.first(where: { $0.id == id }) else { return }
        tab = .playlists
        picked = LibraryGroup.of(playlist, entries)
    }

    /// One edit of the playlists file, and the library's playlists after it (the stack's too, `LibraryStack`).
    func edit(_ call: PieceCore.NoPiece, _ fields: [String: Any]) async -> PlaylistsEdit {
        guard playlistsEditable else { return .failed }
        let change = await playlistsRecord.edit(call, fields)
        if case .failed = change { showProblem(.playlistsFailed) }
        return edited(change)
    }

    /// The pieces' project ids, in the order given, each once.
    private func ids(_ pieces: [URL]) -> [String] {
        var seen = Set<String>()
        return pieces.compactMap { summaries[$0]?.id }.filter { seen.insert($0).inserted }
    }
}
