import SwiftUI

/// The playlists' dialogs (v1.7 p-4, the score-reading spec section 6, by the iPad's patterns): a name for a new playlist
/// or a new name (a name another playlist has offers to open that one, spec 6.5), «Удалить плейлист» confirmed (its
/// pieces stay), and «Добавить пьесы». The screen asks through `ask`; each answer goes to the library's model.
struct PlaylistDialogs: ViewModifier {
    @ObservedObject var library: LibraryModel
    @Binding var ask: PlaylistAsk?
    let text: UIText
    /// A playlist renamed: what this iPad keeps by its name («Держать на этом iPad») goes with it.
    let renamed: (String, String) -> Void
    /// A playlist about to be deleted.
    let deleting: (String) -> Void
    /// Pieces put on a playlist from «Выбрать» are done with.
    let done: () -> Void
    @State private var name = ""
    @State private var taken: ShelfPlaylist?

    func body(content: Content) -> some View {
        content
            .alert(naming.title, isPresented: naming.shown) {
                TextField(text["library.playlistName"], text: $name)
                Button(naming.action) {
                    // Taken now: the alert puts `ask` away as it closes.
                    let asked = ask
                    Task { await answerName(asked) }
                }
                    .disabled(LibraryShelf.clean(name) == nil)
                Button(text["common.cancel"], role: .cancel) { ask = nil }
            }
            .alert(text.format("library.playlistTaken", taken?.name ?? ""), isPresented: Binding { taken != nil } set: { if !$0 { taken = nil } }) {
                Button(text["library.playlistOpen"]) {
                    if let taken { library.openPlaylist(taken.id) }
                    taken = nil
                }
                Button(text["common.cancel"], role: .cancel) { taken = nil }
            }
            .confirmationDialog(text["library.playlistDelete"], isPresented: deletingShown, titleVisibility: .visible) {
                Button(text["library.playlistDelete"], role: .destructive) {
                    let asked = ask
                    Task { await answerDelete(asked) }
                }
                Button(text["home.keep"], role: .cancel) { ask = nil }
            } message: {
                Text(text["library.playlistDeleteMessage"])
            }
            .sheet(item: adding) { group in
                AddPiecesSheet(group: group, entries: library.entries, text: text) { pieces in
                    if let id = group.playlist { _ = await library.addToPlaylist(id, pieces) }
                }
            }
            .onChange(of: ask) { _, now in
                if case .rename(let group) = now { name = group.name ?? "" } else { name = "" }
            }
    }

    /// The name's alert: for a new playlist or a new name.
    private var naming: (title: String, action: String, shown: Binding<Bool>) {
        let shown = Binding<Bool> {
            switch ask {
            case .create, .rename: true
            default: false
            }
        } set: { shown in
            switch ask {
            case .create, .rename: if !shown { ask = nil }
            default: break
            }
        }
        if case .rename = ask { return (text["library.playlistRenameTitle"], text["library.playlistRename"], shown) }
        return (text["library.newPlaylist"], text["library.playlistCreate"], shown)
    }

    private var deletingShown: Binding<Bool> {
        Binding {
            if case .delete = ask { return true }
            return false
        } set: { if !$0, case .delete = ask { ask = nil } }
    }

    private var adding: Binding<LibraryGroup?> {
        Binding {
            if case .addPieces(let group) = ask { return group }
            return nil
        } set: { if $0 == nil, case .addPieces = ask { ask = nil } }
    }

    private func answerName(_ asked: PlaylistAsk?) async {
        ask = nil
        let change: PlaylistsEdit
        switch asked {
        case .create(let pieces):
            // An empty one stands in the list at once, with 0 (spec 6.1); pieces picked are done with.
            change = await library.createPlaylist(name, with: pieces)
            if case .done = change { done() }
        case .rename(let group):
            guard let id = group.playlist, let old = group.name else { return }
            change = await library.renamePlaylist(id, to: name)
            if case .done(let playlists, _) = change, let now = playlists.first(where: { $0.id == id })?.name, now != old { renamed(old, now) }
        default:
            return
        }
        if case .taken(let playlist) = change { taken = playlist }
    }

    private func answerDelete(_ asked: PlaylistAsk?) async {
        guard case .delete(let group) = asked, let id = group.playlist else { return }
        ask = nil
        if let name = group.name { deleting(name) }
        _ = await library.deletePlaylist(id)
    }
}

/// «Добавить пьесы» in an open playlist (as Music's «Добавить музыку»): the library's pieces from A with checkmarks and a
/// search, those already on the playlist ticked and kept; «Добавить» puts the ones ticked here at its end, in the order shown.
struct AddPiecesSheet: View {
    let group: LibraryGroup
    let entries: [LibraryEntry]
    let text: UIText
    let add: ([URL]) async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var ticked: Set<URL> = []
    @State private var adding = false

    var body: some View {
        let shown = LibraryShelf.apply(entries, LibraryQuery(search: search), locale: Locale(identifier: text.language))
        let on = Set(group.order)
        VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
            HStack {
                Button(text["common.cancel"]) { dismiss() }
                    .buttonStyle(DSButtonStyle(kind: .quiet))
                Spacer()
                Text(text["library.addPieces"])
                    .dsType(.title)
                    .foregroundStyle(Color.ds("ink"))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(text["library.addPiecesDone"]) {
                    adding = true
                    let pieces = shown.map(\.url).filter(ticked.contains)
                    Task {
                        await add(pieces)
                        dismiss()
                    }
                }
                .buttonStyle(DSButtonStyle(kind: .primary))
                .disabled(ticked.isEmpty || adding)
            }
            TextField(text["library.searchHint"], text: $search)
                .autocorrectionDisabled()
                .modifier(FieldLook(on: true))
                .accessibilityLabel(text["library.search"])
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(shown) { entry in
                        let already = entry.project.map { on.contains($0) } ?? false
                        let checked = already || ticked.contains(entry.url)
                        Button {
                            if ticked.contains(entry.url) { ticked.remove(entry.url) } else { ticked.insert(entry.url) }
                        } label: {
                            HStack(spacing: CGFloat.ds("s-3")) {
                                TickBox(on: checked)
                                Text(entry.title).dsType(.body).foregroundStyle(Color.ds("ink")).lineLimit(1)
                                Spacer(minLength: CGFloat.ds("s-2"))
                                Text(entry.composer ?? "").dsType(.label).foregroundStyle(Color.ds("ink-2")).lineLimit(1)
                            }
                            .frame(minHeight: CGFloat.ds("h-touch"))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(already)
                        .accessibilityAddTraits(checked ? .isSelected : [])
                    }
                }
            }
        }
        .padding(CGFloat.ds("s-6"))
        .background(Color.ds("surface").ignoresSafeArea())
        .presentationDetents([.large])
        .interactiveDismissDisabled(adding)
    }
}

/// ds.css `.check`: the accent with a white tick when on, a strong hairline when off (the properties' playlists, «Добавить
/// пьесы»).
struct TickBox: View {
    let on: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: CGFloat.ds("r-xs"))
            .fill(on ? Color.ds("accent") : Color.ds("surface-2"))
            .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-xs")).strokeBorder(on ? Color.ds("accent") : Color.ds("hairline-strong"), lineWidth: 1.5))
            .overlay { if on { Icon(name: "check", size: CGFloat.ds("icon-s")).foregroundStyle(Color.ds("on-accent")) } }
            .frame(width: CGFloat.ds("icon-m"), height: CGFloat.ds("icon-m"))
    }
}

extension View {
    func playlistDialogs(
        _ library: LibraryModel, ask: Binding<PlaylistAsk?>, text: UIText, renamed: @escaping (String, String) -> Void,
        deleting: @escaping (String) -> Void, done: @escaping () -> Void
    ) -> some View {
        modifier(PlaylistDialogs(library: library, ask: ask, text: text, renamed: renamed, deleting: deleting, done: done))
    }
}
