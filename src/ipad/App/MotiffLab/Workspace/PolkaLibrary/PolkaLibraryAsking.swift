import SwiftUI

/// What the library asks over its list: a confirmation, a name, or what to do to the pieces ticked (the screen holds one
/// at a time).
enum PolkaLibraryAsking: Equatable {
    /// «Удалить пьесу…» (B-61) or «Удалить…» for the pieces ticked: asked once, with what goes.
    case delete([URL])
    case tagPieces([URL])
    case playlistPieces([URL])
    /// «Все теги», and a tag to take off every piece.
    case allTags
    case removeTag(String)
    case newPlaylist
    case saveSelection
    /// «Настройки», opened on a part.
    case settings(PolkaSettingsSection)
}

/// The dialog of what is asked, and what its answer does: the library's kept paths, the browser's selections and
/// choosing, and a notice when a step did not work.
struct PolkaLibraryAskingDialog: View {
    let asking: PolkaLibraryAsking
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let text: UIText
    /// The pieces deleted here and online (`LibrarySync.deleteHereAndOnline`, the root's).
    let delete: ([URL]) -> Void
    let ask: (PolkaLibraryAsking?) -> Void
    let tell: (PolkaLibraryNotice.What) -> Void

    private func close() { ask(nil) }

    var body: some View {
        switch asking {
        case .delete(let pieces):
            PolkaLibraryDeleteDialog(pieces: pieces, entries: library.entries, text: text, confirm: {
                browser.choose(false)
                delete(pieces)
            }, close: close)
        case .tagPieces(let pieces):
            PolkaLibraryTagPiecesDialog(pieces: pieces, library: library, text: text, done: tagged, close: close)
        case .playlistPieces(let pieces):
            PolkaLibraryPlaylistPiecesDialog(pieces: pieces, library: library, text: text, done: listed, close: close)
        case .allTags:
            PolkaLibraryTagsDialog(library: library, text: text, remove: { ask(.removeTag($0)) },
                                   done: { if !$0 { tell(.tags) } }, close: close)
        case .removeTag(let tag):
            let pieces = PolkaLibraryTagEdit.pieces(with: tag, in: library.entries)
            PolkaLibraryConfirm(title: text.format("polkaLibrary.tags.remove.title", tag),
                                line: text.format("polkaLibrary.tags.remove.line", text.count("polkaLibrary.piecesFrom", pieces.count)),
                                action: text["polkaLibrary.tags.remove"], text: text, confirm: {
                                    Task { tagged(await PolkaLibraryTagEdit.remove(tag).write(to: pieces, in: library)) }
                                }, close: { ask(.allTags) })
        case .newPlaylist:
            PolkaNameDialog(title: text["polkaLibrary.details.newPlaylist"], placeholder: text["polkaLibrary.details.playlistName"],
                            action: text["polkaLibrary.playlists.create"], text: text, save: createPlaylist, close: close)
        case .saveSelection:
            PolkaNameDialog(title: text["polkaLibrary.selections.save"], placeholder: text["polkaLibrary.selections.name"],
                            action: text["polkaLibrary.selections.save"], text: text,
                            line: text["polkaLibrary.selections.save.line"], save: browser.saveSelection, close: close)
        case .settings(let section):
            PolkaSettings(section: section, library: library, text: text, close: close)
        }
    }

    private func tagged(_ all: Bool) {
        if all { browser.choose(false) } else { tell(.tags) }
    }

    private func listed(_ done: Bool) {
        if done { browser.choose(false) } else { tell(.playlists) }
    }

    /// «Новый плейлист» of the column: made empty and shown (a name another playlist has shows that one).
    private func createPlaylist(_ name: String) {
        Task {
            switch await library.createPlaylist(name) {
            case .done: browser.showPlaylist(name)
            case .taken(let playlist): browser.showPlaylist(playlist.name)
            case .failed: tell(.playlists)
            }
        }
    }
}
