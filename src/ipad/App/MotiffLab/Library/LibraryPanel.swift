import SwiftUI

/// What the library's panel keeps from one opening to the next (spec library-on-call §2): the tab, the order of the pieces
/// and the playlist open; the search is cleared as the panel closes.
struct LibraryPanelState: Equatable, Sendable {
    /// The orders the panel offers, in its menu's order.
    static let orders: [LibrarySort] = [.title, .composer, .recent]

    var tab = LibraryTab.all
    var order = LibrarySort.title
    /// The playlist open on the Playlists tab, by its id.
    var playlist: String?
    var search = ""
}

/// The library as a panel over the piece (spec library-on-call §2, Andrei 2026-12-01): «Библиотека» with «Вся библиотека»,
/// «Добавить пьесу» and «Закрыть», the search, «Продолжить», then «Пьесы | Плейлисты» and the order. A tap on a piece opens
/// it in place of the one on screen, which is marked in the list; a playlist opens here in its own order, numbered. All the
/// rest (picking several, folders, recognition, properties, the pieces not on this iPad) is in «Вся библиотека».
/// «Добавить пьесу» opens the ways in as a menu (v1.12), handed in as `addWays` by the screen that presents them.
struct LibraryPanel<AddWays: View>: View {
    @Binding var state: LibraryPanelState
    let entries: [LibraryEntry]
    let playlists: [ShelfPlaylist]
    let continuing: [ContinueItem]
    let summaries: [URL: PieceSummary]
    /// The project file of the piece on screen, marked in the list.
    let current: URL?
    let text: UIText
    let open: (URL) -> Void
    let all: () -> Void
    /// «Добавить пьесу»'s menu: the ways in (`Import/AddPieceMenu`).
    @ViewBuilder let addWays: () -> AddWays
    let close: () -> Void
    @FocusState private var searching: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
            header
            LibrarySearchField(search: $state.search, text: text, focus: $searching)
                .frame(maxWidth: .infinity)
            ScrollView {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-5")) {
                    if state.search.isEmpty {
                        ContinueShelf(items: continuing, summaries: summaries, text: text, open: open)
                    }
                    choices
                    LibraryPanelList(state: $state, entries: entries, playlists: playlists, current: current, text: text, open: open)
                }
                .padding(.bottom, CGFloat.ds("s-6"))
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .padding(.horizontal, CGFloat.ds("s-6"))
        .padding(.top, CGFloat.ds("s-4"))
        .background(Color.ds("surface").ignoresSafeArea())
        .onDisappear { state.search = "" }
    }

    /// «Библиотека», then «Вся библиотека», «Добавить пьесу» and «Закрыть» as icons, named for VoiceOver.
    private var header: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            Text(text["library.title"])
                .dsType(.title)
                .foregroundStyle(Color.ds("ink"))
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CGFloat.ds("s-4"))
            iconButton("expand", text["library.all"], action: all)
            Menu(content: addWays) { icon("plus") }
                .accessibilityLabel(text["library.addPiece"])
            iconButton("close", text["library.closePanel"], action: close)
        }
        .frame(minHeight: CGFloat.ds("h-touch"))
    }

    private func iconButton(_ name: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { icon(name) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
    }

    private func icon(_ name: String) -> some View {
        Icon(name: name, size: CGFloat.ds("icon-l"))
            .foregroundStyle(Color.ds("ink"))
            .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
            .contentShape(Rectangle())
    }

    /// «Пьесы | Плейлисты», and the order of the pieces at the right.
    private var choices: some View {
        HStack(spacing: CGFloat.ds("s-3")) {
            SegmentedChoice(options: LibraryTab.allCases.map { ($0, LibraryTabs.label($0, text)) }, chosen: state.tab, label: text["library.tabs"]) { tab in
                state.tab = tab
            }
            .fixedSize()
            Spacer(minLength: CGFloat.ds("s-2"))
            if state.tab == .all {
                Menu {
                    ForEach(LibraryPanelState.orders, id: \.self) { order in
                        Button {
                            state.order = order
                        } label: {
                            if order == state.order { Label(Self.orderName(order, text), systemImage: "checkmark") } else { Text(Self.orderName(order, text)) }
                        }
                    }
                } label: {
                    HStack(spacing: CGFloat.ds("s-1")) {
                        Text(Self.orderName(state.order, text)).lineLimit(1)
                        Icon(name: "chevd", size: CGFloat.ds("icon-s"))
                    }
                    .dsType(.label)
                    .foregroundStyle(Color.ds("ink-2"))
                    .frame(minHeight: CGFloat.ds("h-touch"))
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(text["library.order"])
                .accessibilityValue(Self.orderName(state.order, text))
            }
        }
    }

    static func orderName(_ order: LibrarySort, _ text: UIText) -> String {
        switch order {
        case .composer: text["library.orderComposer"]
        case .recent: text["library.orderRecent"]
        case .title, .own: text["library.orderTitle"]
        }
    }
}

/// The panel's list: the pieces in the order chosen (by composer under their names), or the playlists, or the pieces of the
/// playlist open, numbered in its own order; «Ничего не нашлось» when the search finds nothing.
struct LibraryPanelList: View {
    @Binding var state: LibraryPanelState
    let entries: [LibraryEntry]
    let playlists: [ShelfPlaylist]
    let current: URL?
    let text: UIText
    let open: (URL) -> Void

    private var locale: Locale { Locale(identifier: text.language) }
    private var searched: [LibraryEntry] { LibraryShelf.apply(entries, LibraryQuery(search: state.search), locale: locale) }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            switch state.tab {
            case .all: pieces
            case .playlists: playlistsList
            }
        }
    }

    @ViewBuilder private var pieces: some View {
        if searched.isEmpty {
            nothing
        } else if state.order == .composer {
            ForEach(LibraryShelf.byComposer(searched, locale: locale)) { section in
                Text(section.composer ?? text["library.noComposer"])
                    .dsType(.label)
                    .foregroundStyle(Color.ds("ink-2"))
                    .padding(.top, CGFloat.ds("s-4"))
                    .accessibilityAddTraits(.isHeader)
                ForEach(section.pieces) { entry in row(entry, composer: false) }
            }
        } else {
            let ordered = LibraryShelf.apply(entries, LibraryQuery(search: state.search, sort: state.order), locale: locale)
            ForEach(ordered) { entry in row(entry) }
        }
    }

    /// The playlists from A, or the one open with its pieces in its own order; one deleted meanwhile shows the list again.
    @ViewBuilder private var playlistsList: some View {
        let rows = LibraryShelf.playlistRows(playlists, searched, searching: !state.search.isEmpty, locale: locale)
        if let id = state.playlist, let shown = playlists.first(where: { $0.id == id }) {
            let group = LibraryGroup.of(shown, entries)
            HStack(spacing: CGFloat.ds("s-2")) {
                BackChip(label: LibraryTabs.label(.playlists, text), text: text) { state.playlist = nil }
                Text(shown.name)
                    .dsType(.heading)
                    .foregroundStyle(Color.ds("ink"))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.bottom, CGFloat.ds("s-2"))
            let inOrder = LibraryShelf.pieces(on: group, searched, own: true)
            if inOrder.isEmpty { nothing }
            ForEach(Array(inOrder.enumerated()), id: \.element.id) { index, entry in row(entry, number: index + 1) }
        } else if rows.isEmpty {
            nothing
        } else {
            ForEach(rows) { group in
                Button {
                    state.playlist = group.playlist
                } label: {
                    HStack(spacing: CGFloat.ds("s-3")) {
                        Text(group.name ?? "")
                            .font(DesignTokens.font(display: true, weight: 500, size: 19, relativeTo: .title3))
                            .foregroundStyle(Color.ds("ink"))
                            .lineLimit(1)
                        Spacer(minLength: CGFloat.ds("s-2"))
                        Text(text.count("library.pieces", group.count)).dsType(.label).foregroundStyle(Color.ds("ink-2"))
                        Icon(name: "fwd", size: CGFloat.ds("icon-s")).foregroundStyle(Color.ds("ink-3"))
                    }
                    .frame(minHeight: CGFloat.ds("h-touch") + CGFloat.ds("s-2"))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .bottom) { Rectangle().fill(Color.ds("hairline")).frame(height: 1) }
            }
        }
    }

    private var nothing: some View {
        Text(state.search.isEmpty ? text["library.emptyPlaylist"] : text["library.noneMatch"])
            .dsType(.body)
            .foregroundStyle(Color.ds("ink-2"))
            .padding(.vertical, CGFloat.ds("s-4"))
    }

    /// One piece: its number in a playlist, its title, its composer (not under the composer's name) and when it was opened
    /// («Бетховен · вчера», as a card of «Продолжить» says it, v1.13), and what it holds; the piece on screen in the accent's
    /// tint.
    private func row(_ entry: LibraryEntry, composer: Bool = true, number: Int? = nil) -> some View {
        let on = entry.url.lastPathComponent == current?.lastPathComponent
        return Button {
            open(entry.url)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-3")) {
                if let number {
                    Text("\(number)").dsType(.label).foregroundStyle(Color.ds("ink-3")).monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title)
                        .font(DesignTokens.font(display: true, weight: 500, size: 19, relativeTo: .title3))
                        .foregroundStyle(Color.ds("ink"))
                        .lineLimit(1)
                    Text([composer ? entry.composer : nil, LibraryShelf.when(entry.modified, text)].compactMap { $0 }.joined(separator: " · "))
                        .dsType(.caption).foregroundStyle(Color.ds("ink-2")).lineLimit(1)
                }
                Spacer(minLength: CGFloat.ds("s-2"))
                SourceIcons(sources: entry.sources, text: text)
            }
            .padding(.vertical, CGFloat.ds("s-3"))
            .padding(.horizontal, CGFloat.ds("s-3"))
            .background(on ? Color.ds("accent-tint") : Color.clear, in: RoundedRectangle(cornerRadius: CGFloat.ds("r-s")))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -CGFloat.ds("s-3"))
        .overlay(alignment: .bottom) { if !on { Rectangle().fill(Color.ds("hairline")).frame(height: 1) } }
        .accessibilityAddTraits(on ? .isSelected : [])
        .id(entry.id)
    }
}

/// The panel over the piece (spec library-on-call §2): it comes in from the left over the notes, which stay behind it
/// dimmed; a touch beside it closes it and changes nothing. In portrait it is wider, about three quarters of the screen.
/// No swipe from the edge opens it: on «По страницам» that swipe turns the page.
struct LibraryPanelLayer<Panel: View>: View {
    let open: Bool
    let close: () -> Void
    @ViewBuilder let panel: () -> Panel

    var body: some View {
        GeometryReader { screen in
            let landscape = screen.size.width > screen.size.height
            ZStack(alignment: .leading) {
                if open {
                    Color.ds("dim")
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture(perform: close)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    panel()
                        .frame(width: landscape ? Swift.min(452, screen.size.width * 0.42) : (screen.size.width * 0.75).rounded())
                        .frame(maxHeight: .infinity)
                        .dsShadow("shadow-sheet")
                        .transition(.move(edge: .leading))
                        .accessibilityAddTraits(.isModal)
                }
            }
            .animation(.ds("t-base"), value: open)
        }
        // Closed, every touch goes to the piece under it.
        .allowsHitTesting(open)
    }
}
