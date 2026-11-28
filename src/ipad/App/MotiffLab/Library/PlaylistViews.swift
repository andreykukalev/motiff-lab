import SwiftUI

/// What the shelf offers on the playlists (v1.7 p-4, the score-reading spec section 6), handed down by the screen: the
/// asks the screen answers with its dialogs (`PlaylistDialogs`), and the edits of the playlist open. Nothing is offered
/// while the playlists file is read-only (`editable`).
struct PlaylistControls {
    var editable = false
    var ask: (PlaylistAsk) -> Void = { _ in }
    /// «Убрать из плейлиста» on a piece of the playlist open.
    var remove: (LibraryEntry) -> Void = { _ in }
    /// A drag in the playlist open: the pieces go before the one given, or to the end.
    var move: ([URL], URL?) -> Void = { _, _ in }
}

private struct RemoveFromPlaylistKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// «Убрать из плейлиста» for the line it is given to, in an open playlist; nil elsewhere.
    var removeFromPlaylist: (() -> Void)? {
        get { self[RemoveFromPlaylistKey.self] }
        set { self[RemoveFromPlaylistKey.self] = newValue }
    }
}

/// A step on the playlists that needs the player's word: a name for a new playlist (with the pieces picked to go on it),
/// a new name, the delete confirmed, or the pieces to add.
enum PlaylistAsk: Identifiable, Equatable {
    case create(pieces: [URL])
    case rename(LibraryGroup)
    case delete(LibraryGroup)
    case addPieces(LibraryGroup)

    var id: String {
        switch self {
        case .create: "create"
        case .rename(let group): "rename-" + (group.playlist ?? "")
        case .delete(let group): "delete-" + (group.playlist ?? "")
        case .addPieces(let group): "add-" + (group.playlist ?? "")
        }
    }
}

/// «Новый плейлист» at the top of the Playlists tab (as in Music): a name, then an empty playlist in the list at once.
struct NewPlaylistRow: View {
    let text: UIText
    let create: () -> Void

    var body: some View {
        Button(action: create) {
            HStack(spacing: CGFloat.ds("s-3")) {
                Icon(name: "plus")
                Text(text["library.newPlaylist"])
            }
            .dsType(.body)
            .foregroundStyle(Color.ds("accent"))
            .frame(minHeight: CGFloat.ds("h-touch"))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Beside an open playlist's name: «Добавить пьесы», the order (the player's own by default, by title, composer or date
/// as the column headings), and «Изменить», which turns on the drag handles in the player's own order, «Готово» off.
struct PlaylistTools: View {
    let group: LibraryGroup
    @Binding var query: LibraryQuery
    @Binding var reordering: Bool
    let controls: PlaylistControls
    let text: UIText

    var body: some View {
        HStack(spacing: CGFloat.ds("s-3")) {
            if controls.editable && !reordering {
                Button(text["library.addPieces"]) { controls.ask(.addPieces(group)) }
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
            }
            if !reordering {
                order
            }
            if controls.editable && group.count > 1 {
                Button(reordering ? text["library.done"] : text["library.edit"]) {
                    if !reordering {
                        query.sort = .own
                        query.ascending = true
                    }
                    reordering.toggle()
                }
                .buttonStyle(DSButtonStyle(kind: reordering ? .primary : .quiet, compact: true))
            }
        }
    }

    private var order: some View {
        Menu {
            ForEach(Self.orders, id: \.self) { sort in
                Button {
                    query.sort = sort
                    query.ascending = true
                } label: {
                    if query.sort == sort { Label(Self.label(sort, text), systemImage: "checkmark") } else { Text(Self.label(sort, text)) }
                }
            }
        } label: {
            HStack(spacing: CGFloat.ds("s-2")) {
                Text(Self.label(query.sort, text)).lineLimit(1)
                Icon(name: "chevd", size: CGFloat.ds("icon-s"))
            }
            .dsType(.label)
            .foregroundStyle(Color.ds("ink"))
            .padding(.horizontal, CGFloat.ds("s-4"))
            .frame(minHeight: CGFloat.ds("h-control"))
            .background(Color.ds("surface"), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.ds("hairline-strong")))
            .contentShape(Capsule())
        }
        .accessibilityLabel(text["library.order"])
        .accessibilityValue(Self.label(query.sort, text))
    }

    /// The orders a playlist offers, its own first.
    static let orders: [LibrarySort] = [.own, .title, .composer, .recent]

    static func label(_ sort: LibrarySort, _ text: UIText) -> String {
        switch sort {
        case .own: text["library.orderOwn"]
        case .title: text["library.orderTitle"]
        case .composer: text["library.orderComposer"]
        case .recent: text["library.orderOpened"]
        }
    }
}

/// An open playlist in «Изменить» (as Music's): each piece with its handle; a piece dragged by it and dropped on another
/// goes before that one, dropped on the last line's space to the end. VoiceOver moves a piece with «Выше» and «Ниже».
struct PlaylistOrderList: View {
    let entries: [LibraryEntry]
    let text: UIText
    let move: ([URL], URL?) -> Void

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                row(entry)
                    .dropDestination(for: String.self) { dropped, _ in
                        drop(dropped, before: entry.url)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAction(named: text["library.moveUp"]) {
                        if index > 0 { move([entry.url], entries[index - 1].url) }
                    }
                    .accessibilityAction(named: text["library.moveDown"]) {
                        if index + 1 < entries.count { move([entry.url], index + 2 < entries.count ? entries[index + 2].url : nil) }
                    }
            }
            Color.clear
                .frame(height: CGFloat.ds("h-touch"))
                .dropDestination(for: String.self) { dropped, _ in drop(dropped, before: nil) }
                .accessibilityHidden(true)
        }
    }

    private func row(_ entry: LibraryEntry) -> some View {
        HStack(spacing: CGFloat.ds("s-4")) {
            Text(entry.title)
                .font(DesignTokens.font(display: true, weight: 500, size: 19, relativeTo: .title3))
                .foregroundStyle(Color.ds("ink"))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(entry.composer ?? "")
                .dsType(.body)
                .foregroundStyle(Color.ds("ink-2"))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Icon(name: "move")
                .foregroundStyle(Color.ds("ink-2"))
                .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
                .contentShape(Rectangle())
                .draggable(entry.url.absoluteString)
                .accessibilityLabel(text["library.dragHandle"])
        }
        .padding(.horizontal, CGFloat.ds("s-4"))
        .frame(minHeight: CGFloat.ds("h-touch") + CGFloat.ds("s-4"))
        .background(Color.ds("desk"))
        .overlay(alignment: .bottom) { Rectangle().fill(Color.ds("hairline")).frame(height: 1) }
    }

    /// A drop: the line dragged (its file's address) goes before the one it was dropped on; on itself nothing moves.
    private func drop(_ dropped: [String], before: URL?) -> Bool {
        let urls = dropped.compactMap(URL.init(string:)).filter { url in entries.contains { $0.url == url } && url != before }
        guard !urls.isEmpty else { return false }
        move(urls, before)
        return true
    }
}

/// «Выбрать» in the list of pieces (as in Files): how many pieces are picked, «В плейлист…» with the library's playlists
/// and «Новый плейлист…», and «Готово», which ends picking.
struct PlaylistPickingBar: View {
    @Binding var picked: Set<URL>?
    let shown: [LibraryEntry]
    let playlists: [ShelfPlaylist]
    let text: UIText
    let add: (ShelfPlaylist, [URL]) -> Void
    let create: ([URL]) -> Void

    var body: some View {
        if let picked {
            // In the order the list shows them.
            let pieces = shown.map(\.url).filter(picked.contains)
            HStack(spacing: CGFloat.ds("s-4")) {
                Text(text.format("library.selected", String(pieces.count)))
                    .dsType(.bodyStrong)
                    .foregroundStyle(Color.ds("ink"))
                Spacer(minLength: CGFloat.ds("s-2"))
                Menu {
                    ForEach(playlists.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) { playlist in
                        Button(playlist.name) { add(playlist, pieces) }
                    }
                    Button(text["library.newPlaylist"] + "…") { create(pieces) }
                } label: {
                    Text(text["library.toPlaylist"])
                }
                .menuStyle(.button)
                .buttonStyle(DSButtonStyle(kind: .primary))
                .disabled(pieces.isEmpty)
                Button(text["library.done"]) { self.picked = nil }
                    .buttonStyle(DSButtonStyle(kind: .quiet))
            }
        }
    }
}

/// A playlist's long press on the Playlists tab: «Переименовать» and «Удалить плейлист» (asking once more); the same as
/// VoiceOver actions. Nothing on a composer's line or while the playlists cannot be changed.
struct PlaylistMenu: ViewModifier {
    let row: LibraryGroup
    let text: UIText
    let ask: ((PlaylistAsk) -> Void)?

    func body(content: Content) -> some View {
        if let ask {
            content
                .contextMenu {
                    Button(text["library.playlistRename"]) { ask(.rename(row)) }
                    Button(text["library.playlistDelete"], role: .destructive) { ask(.delete(row)) }
                }
                .accessibilityAction(named: text["library.playlistRename"]) { ask(.rename(row)) }
                .accessibilityAction(named: text["library.playlistDelete"]) { ask(.delete(row)) }
        } else {
            content
        }
    }
}
