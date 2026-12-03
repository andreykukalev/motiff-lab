import SwiftUI

/// The library's shelf (version 0.2, ux-prototype/v2/screens/lib-1-list.png; spec library-on-call §3): the tabs, then the
/// list of pieces with its columns and, at its end while there are some, the pieces saved online that are not here (#479),
/// or the playlists with their pieces; and a way back to everything when the search or a filter finds nothing.
struct LibraryShelfView: View {
    let page: LibraryPage
    let composers: [String]
    let tags: [String]
    let playlists: [String]
    /// Some piece has a guitar draft (v1.9 и-4): the filter «Для гитары» is offered.
    var hasGuitar = false
    @Binding var tab: LibraryTab
    @Binding var query: LibraryQuery
    @Binding var picked: LibraryGroup?
    let text: UIText
    /// Beside a playlist's name: «Держать на этом iPad» (version 0.5).
    let playlistAccessory: (String) -> AnyView
    /// The pieces picked to recognise and each piece's recognition (version 0.5).
    let marks: LibraryMarks
    /// The pieces saved online that are not on this iPad, a section at the end of the list of pieces; nil or none hides it.
    var online: OnlineTab?
    /// What the playlists offer (v1.7 p-4): «Новый плейлист», a playlist's long press, the tools of the one open.
    var playlistControls = PlaylistControls()
    /// The playlist open is in «Изменить»: its pieces are dragged by their handles.
    @State private var reordering = false
    let open: (URL) -> Void
    let edit: (LibraryEntry) -> Void
    let delete: (URL) -> Void

    /// The columns of the cards of the pieces saved online.
    static let columns = [GridItem(.adaptive(minimum: 320), spacing: CGFloat.ds("s-6"), alignment: .top)]

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
            LibraryTabs(
                tab: $tab, query: $query, composers: composers, tags: tags, playlists: playlists, text: text, hasGuitar: hasGuitar,
                select: page.groups == nil && !reordering ? playlistControls.select : nil
            )
            if tab == .playlists, let picked {
                HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-3")) {
                    BackChip(label: LibraryTabs.label(tab, text), text: text) { self.picked = nil }
                    Text(picked.name ?? "")
                        .dsType(.title)
                        .foregroundStyle(Color.ds("ink"))
                        .accessibilityAddTraits(.isHeader)
                    if let name = picked.name {
                        Spacer(minLength: CGFloat.ds("s-4"))
                        playlistAccessory(name)
                    }
                }
                // A row of their own, so a narrow window (Split View, portrait) keeps the name whole.
                PlaylistTools(group: picked, query: $query, reordering: $reordering, controls: playlistControls, text: text)
            }
            if tab == .playlists && picked == nil && playlistControls.editable {
                NewPlaylistRow(text: text) { playlistControls.ask(.create(pieces: [])) }
            }
            if page.isEmpty {
                empty
            } else if let rows = page.groups {
                GroupList(rows: rows, text: text, ask: tab == .playlists && playlistControls.editable ? playlistControls.ask : nil) { picked = $0 }
            } else if reordering && tab == .playlists && picked != nil {
                PlaylistOrderList(entries: page.pieces, text: text, move: playlistControls.move)
            } else {
                LibraryList(
                    entries: page.pieces, query: $query, text: text, open: { open($0.url) }, edit: edit, delete: { delete($0.url) },
                    remove: tab == .playlists && picked != nil && playlistControls.editable ? playlistControls.remove : nil
                )
                .environment(\.libraryMarks, marks)
            }
            if tab == .all { onlineSection }
        }
        // Another playlist, another tab or another order: the handles go.
        .onChange(of: picked?.playlist) { _, _ in reordering = false }
        .onChange(of: tab) { _, _ in reordering = false }
        .onChange(of: query.sort) { _, sort in if sort != .own { reordering = false } }
    }

    /// «Нет на этом iPad» (spec library-on-call §3): the pieces saved online that are not here and that the search finds,
    /// under the list of pieces, while there are some.
    @ViewBuilder
    private var onlineSection: some View {
        let found = LibraryShelf.online(online?.projects ?? [], search: query.search, locale: Locale(identifier: text.language))
        if let online, !found.isEmpty {
            OnlineList(projects: found, text: text, get: online.get)
                .padding(.top, CGFloat.ds("s-6"))
        }
    }

    /// Nothing to show: when the search or a filter narrows the shelf, the way back to all of it; with no playlists yet, how
    /// one is made, and a playlist with no piece here, how pieces go on it; another empty tab says nothing.
    @ViewBuilder
    private var empty: some View {
        if tab == .playlists && !query.narrows {
            Text(picked == nil ? text["library.noPlaylists"] : text["library.emptyPlaylist"])
                .dsType(.body)
                .foregroundStyle(Color.ds("ink-2"))
                .padding(.top, CGFloat.ds("s-4"))
        } else if query.narrows {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
                Text(text["library.noneMatch"])
                    .dsType(.body)
                    .foregroundStyle(Color.ds("ink-2"))
                Button(text["library.clearFilters"]) { query = query.cleared }
                    .buttonStyle(DSButtonStyle(kind: .secondary))
            }
            .padding(.top, CGFloat.ds("s-4"))
        }
    }
}
