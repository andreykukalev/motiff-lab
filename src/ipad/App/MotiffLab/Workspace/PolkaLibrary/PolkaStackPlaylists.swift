import SwiftUI

/// What «•••» at the stack holds (canvas SP-02, SP-04; behavior.md, part 11, «Стопка и плейлисты»): «Сохранить плейлистом», after which the
/// new playlist's name stands in its place to be changed; for a stack that differs from its playlist «Обновить плейлист» and «Сохранить
/// новым»; «Взять из плейлиста», which lists the playlists in the same menu and, over a stack with pieces, asks as «Сделать стопкой» does.
struct PolkaStackPlaylists: View {
    private enum Page: Equatable {
        case ways, playlists
        case choice(ShelfPlaylist)
    }

    @ObservedObject var stack: LibraryStack
    let library: LibraryModel
    let text: UIText
    /// The stack was taken from a playlist, or joined with one.
    let taken: (StackStep) -> Void
    /// What was not done, in words, and whether the menu is going, a name being kept as it goes; nil: the change was made.
    let tell: (_ words: String?, _ closing: Bool) -> Void
    let close: () -> Void
    @State private var page = Page.ways
    /// The playlist the stack was saved as while the menu is open, whose name can be written.
    @State private var saved: String?

    var body: some View {
        switch page {
        case .ways:
            if !stack.rows.isEmpty { keeping }
            item("polkaStack.take", .plus) { page = .playlists }
                .polkaUnavailable(library.shelfPlaylists.isEmpty ? text["polkaLibrary.playlists.none"] : nil)
        case .playlists:
            ForEach(library.shelfPlaylists, id: \.id) { playlist in
                let offer = stack.offer(playlist)
                PolkaMenuItem(title: playlist.name, detail: text.count("polkaLibrary.pieces", LibraryGroup.of(playlist, library.entries).count),
                              sign: .list, close: {}, action: { pick(playlist, offer) })
                    .polkaUnavailable(unavailable(offer))
            }
        case .choice(let playlist):
            if case .choice(let choice) = stack.offer(playlist) {
                PolkaMenuItem(title: text["polkaStack.replace"], detail: PolkaLibraryStackChoice.replaced(choice, text), close: close) {
                    replace(with: playlist, keepingAs: choice.name)
                }
                PolkaMenuItem(title: text["polkaStack.join"], detail: PolkaLibraryStackChoice.joined(choice, text), close: close) {
                    done(stack.join(with: playlist)) { .added($0) }
                }
                .polkaUnavailable(choice.adds == 0 ? PolkaLibraryStackChoice.joined(choice, text) : nil)
                PolkaMenuItem(title: text["polkaStack.notNow"], close: close) {}
            }
        }
    }

    // MARK: - Kept as a playlist

    @ViewBuilder private var keeping: some View {
        switch stack.keeping {
        case .nowhere:
            item("polkaStack.save", .list, save)
        case .saved(let playlist) where playlist.id == saved:
            PolkaStackName(name: playlist.name, text: text) { await rename(playlist, to: $0, closing: $1) }.polkaMenuRow()
        case .saved(let playlist):
            Text(text.format("polkaStack.savedAs", playlist.name)).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted).polkaMenuRow()
        case .differs(let playlist):
            PolkaMenuItem(title: text["polkaStack.update"], detail: playlist.name, sign: .list, close: close) {
                Task { told(await stack.update()) }
            }
            item("polkaStack.saveNew", .plus, save)
        }
    }

    /// An item that leaves the menu open.
    private func item(_ words: String, _ sign: PolkaIconName, _ act: @escaping () -> Void) -> some View {
        PolkaMenuItem(title: text[words], sign: sign, close: {}, action: act)
    }

    private func save() {
        Task {
            let edit = await stack.save()
            if case .done(let step) = edit, case .made(let playlist)? = step.playlist {
                saved = playlist.id
                UIAccessibility.post(notification: .announcement, argument: text.format("polkaStack.savedAs", playlist.name))
            }
            told(edit)
        }
    }

    private func told(_ edit: StackEdit) {
        tell(edit == .failed ? playlistsKept : nil, false)
    }

    private var playlistsKept: String { text["polkaLibrary.told.playlists"] + ". " + text["polkaLibrary.told.again"] }

    /// Whether the playlist has the name now.
    private func rename(_ playlist: ShelfPlaylist, to name: String, closing: Bool) async -> Bool {
        let problem: String?
        switch await library.renamePlaylist(playlist.id, to: name) {
        case .done: problem = nil
        case .taken(let other): problem = text.format("polkaStack.name.taken", other.name)
        case .failed: problem = playlistsKept
        }
        tell(problem, closing)
        return problem == nil
    }

    // MARK: - Taken from a playlist

    private func unavailable(_ offer: StackOffer) -> String? {
        switch offer {
        case .nothing: text["polkaStack.take.nothing"]
        case .same: text["polkaStack.make.same"]
        case .atOnce, .choice: nil
        }
    }

    private func pick(_ playlist: ShelfPlaylist, _ offer: StackOffer) {
        if case .choice = offer { return page = .choice(playlist) }
        close()
        replace(with: playlist)
    }

    private func replace(with playlist: ShelfPlaylist, keepingAs name: String? = nil) {
        Task { done(await stack.replace(with: playlist, keepingAs: name)) { .made($0) } }
    }

    private func done(_ edit: StackEdit, _ news: (StackStep) -> PolkaLibraryStackNews) {
        if case .done(let step) = edit {
            taken(step)
            let (happened, more) = news(step).words(text)
            UIAccessibility.post(notification: .announcement, argument: [happened, more].compactMap { $0 }.joined(separator: ". "))
        }
        tell(edit == .failed ? text["polkaStack.failed"] : nil, false)
    }
}

/// «Сохранена» and the new playlist's name in a field, kept as the writing ends or the menu closes.
private struct PolkaStackName: View {
    let name: String
    let text: UIText
    /// Whether the playlist took the name; asked for as the menu closes too.
    let rename: (_ name: String, _ closing: Bool) async -> Bool
    @State private var typed: String
    /// The name the playlist is being given.
    @State private var asked: String?
    @FocusState private var focused: Bool

    init(name: String, text: UIText, rename: @escaping (_ name: String, _ closing: Bool) async -> Bool) {
        self.name = name
        self.text = text
        self.rename = rename
        _typed = State(initialValue: name)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(text["polkaStack.saved"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            TextField(text["polkaStack.name"], text: $typed)
                .polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                .focused($focused)
                .submitLabel(.done)
                .padding(.horizontal, PolkaSpace.md)
                .polkaField(focused: focused)
        }
        .onChange(of: focused) { _, now in if !now { keep() } }
        .onDisappear { keep(closing: true) }
    }

    /// An empty name, or one the playlist did not take, leaves the one it had.
    private func keep(closing: Bool = false) {
        guard let written = LibraryShelf.clean(typed) else { return typed = name }
        guard written != name, written != asked else { return }
        asked = written
        Task {
            if await !rename(written, closing) { typed = name }
            asked = nil
        }
    }
}
