import SwiftUI

/// «Выбрать» (brief 6.8.2 item 8; canvas B-58's button, the rest not drawn: built from the kit's parts): over the list, how
/// many pieces are ticked and, once one is, what can be done to them all at once («Поставить тег», «Добавить в
/// плейлист», «Добавить в стопку», «Удалить…», which asks once with the count), and «Закончить выбор», which ends the choosing (kit rules: a
/// button names the action and its object, never «Готово»; S6 of the 1.22 screen check).
struct PolkaLibraryChoosingBar: View {
    let count: Int
    let playlists: Bool
    let text: UIText
    let tag: () -> Void
    let playlist: () -> Void
    var stack: (() -> Void)?
    let delete: () -> Void
    let done: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: PolkaSpace.sm) {
                Text(text.format("polkaLibrary.choose.count", String(count)))
                    .polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).monospacedDigit()
                    .accessibilityAddTraits(.updatesFrequently)
                if count > 0 {
                    Button(action: tag) {
                        Label { Text(text["polkaLibrary.choose.tag"]) } icon: { PolkaIcon(.tag, size: PolkaMeasure.iconMedium) }
                    }
                    .buttonStyle(.polka(.normal))
                    if playlists {
                        Button(action: playlist) {
                            Label { Text(text["polkaLibrary.choose.playlist"]) } icon: { PolkaIcon(.list, size: PolkaMeasure.iconMedium) }
                        }
                        .buttonStyle(.polka(.normal))
                    }
                    if let stack {
                        Button(action: stack) {
                            Label { Text(text["polkaStack.add"]) } icon: { PolkaIcon(.stopkaDobavit, size: PolkaMeasure.iconMedium) }
                        }
                        .buttonStyle(.polka(.normal))
                    }
                    Button(text["polkaLibrary.choose.delete"], action: delete).buttonStyle(.polka(.danger))
                }
                Button(text["polkaLibrary.choose.done"], action: done).buttonStyle(.polka(.text))
            }
        }
        .polkaScrollsInBar()
    }
}

/// «Поставить тег» for the pieces ticked: the tags typed or picked (the library's offered under the field from the start,
/// brief 4.1.14), then «Поставить тег», which says why it waits while none is; each piece keeps its own tags.
struct PolkaLibraryTagPiecesDialog: View {
    let pieces: [URL]
    @ObservedObject var library: LibraryModel
    let text: UIText
    let done: (Bool) -> Void
    let close: () -> Void
    @State private var tags: [String] = []
    @State private var typed = ""
    @State private var saving = false

    private var chosen: [String] { LibraryShelf.adding(typed, to: tags, library: library.tags) }

    var body: some View {
        PolkaDialog(title: text["polkaLibrary.choose.tag"], width: PolkaMeasure.dialogNarrowWidth, close: close) {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                Text(text.count("polkaLibrary.pieces", pieces.count)).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                PolkaLibraryTagsField(tags: $tags, typed: $typed, library: library, text: text, opensEmpty: true, offersAll: true)
                if let why = Self.cannotPut(chosen, library: library.tags, text: text) {
                    Text(why).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
            }
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(text["polkaLibrary.choose.tag.put"]) { Task { await put() } }
                    .buttonStyle(.polka(.main))
                    .polkaUnavailable(Self.cannotPut(chosen, library: library.tags, text: text))
                    .disabled(saving)
            }
        }
    }

    /// Why «Поставить тег» waits (kit rules, «Недоступное»: said beside it): no tag picked or typed yet.
    static func cannotPut(_ chosen: [String], library: [String], text: UIText) -> String? {
        guard chosen.isEmpty else { return nil }
        return text[library.isEmpty ? "polkaLibrary.choose.tag.typeOne" : "polkaLibrary.choose.tag.pickOne"]
    }

    private func put() async {
        saving = true
        let all = await PolkaLibraryTagEdit.add(chosen).write(to: pieces, in: library)
        close()
        done(all)
    }
}

/// «Добавить в плейлист» for the pieces ticked: each playlist a row that adds them at its end, and a new playlist named
/// with them on it (a name another playlist has adds them to that one).
struct PolkaLibraryPlaylistPiecesDialog: View {
    let pieces: [URL]
    @ObservedObject var library: LibraryModel
    let text: UIText
    let done: (Bool) -> Void
    let close: () -> Void
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        PolkaDialog(title: text["polkaLibrary.choose.playlist"], width: PolkaMeasure.dialogNarrowWidth, close: close) {
            PolkaCloseButton(title: text["polkaLibrary.close"], close: close)
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                Text(text.count("polkaLibrary.pieces", pieces.count)).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                PolkaLibrarySuggestions(rows: library.shelfPlaylists.map { playlist in
                    PolkaLibrarySuggestion(icon: .list, title: playlist.name, detail: nil) { add(to: playlist.id) }
                })
                PolkaLabelledField(label: text["polkaLibrary.details.playlistName"], focused: focused, opensEmpty: true) {
                    HStack(spacing: PolkaSpace.sm) {
                        TextField("", text: $name)
                            .focused($focused)
                            .submitLabel(.done)
                            .onSubmit(create)
                            .accessibilityLabel(text["polkaLibrary.details.playlistName"])
                        if LibraryShelf.clean(name) != nil {
                            Button(text["polkaLibrary.details.newPlaylist"], action: create).buttonStyle(.polka(.text))
                        }
                    }
                }
            }
        } footer: {
            EmptyView()
        }
    }

    private func add(to id: String) {
        Task {
            let edit = await library.addToPlaylist(id, pieces)
            finish(edit)
        }
    }

    private func create() {
        guard let clean = LibraryShelf.clean(name) else { return }
        Task {
            let edit = await library.createPlaylist(clean, with: pieces)
            if case .taken(let playlist) = edit { return finish(await library.addToPlaylist(playlist.id, pieces)) }
            finish(edit)
        }
    }

    private func finish(_ edit: PlaylistsEdit) {
        close()
        if case .failed = edit { return done(false) }
        done(true)
    }
}
