import SwiftUI

/// The library's column of sections (kit rules, «Области»: 304 wide; canvas L2-01, IN-45), in three groups: «Недавние», «Стопка»,
/// «Все пьесы» and «Классика»; «Плейлисты», with «Новый плейлист» under them; «Теги и отборы», the three most used tags
/// (`LibraryShelf.columnTags`; brief 7.22, item 5), the saved selections (each deleted from its context menu) and, the
/// last, «Метки приёмов» (T-03), always there and with no number, all the tags opening from the group's name, «Все · 14».
/// Under a rule «Мои наблюдения» (B-155); «Справка» and «Играть поверх» of the canvas come with their screens: a row
/// always opens something. The section shown is a row filled `band` in an `edge` frame, its words still `ink`, and read as
/// selected (kit, «Весь холст…»). At the foot the account and «Настройки» (PolkaLibraryFoot, AC-03). In portrait the
/// same column opens from «Разделы» (P-05).
struct PolkaLibrarySections: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    /// How many pieces are on the stack.
    let onStack: Int
    let text: UIText
    let ask: (PolkaLibraryAsking) -> Void
    /// A section was chosen (portrait closes the column).
    var chosen: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                Text(text["polkaLibrary.title"]).polkaText(PolkaType.display).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.leading, PolkaSpace.sm)
                    .frame(minHeight: PolkaSize.topbar)
                pieces
                heading(text["polkaLibrary.playlists"])
                if library.shelfPlaylists.isEmpty {
                    caption(text["polkaLibrary.playlists.none"])
                }
                ForEach(library.shelfPlaylists, id: \.id) { playlist in
                    row(.list, playlist.name, count: LibraryGroup.of(playlist, library.entries).count,
                        chosen: browser.onlyPlaylist == playlist.name) { browser.showPlaylist(playlist.name) }
                }
                if library.playlistsEditable { newPlaylist }
                tagsAndSelections
                PolkaRule().padding(.horizontal, PolkaSpace.sm).padding(.vertical, PolkaSpace.sm)
                row(.draft, text["polkaLibrary.observations"], count: nil, chosen: browser.observationsShown) { browser.showObservations() }
            }
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PolkaLibraryFoot(text: text, chosen: chosen)
                .padding(.horizontal, PolkaSpace.md)
                .padding(.vertical, PolkaSpace.sm)
                .polkaCatches()
                .background(PolkaColor.surface2)
        }
        .background(PolkaColor.surface2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaLibrary.sections"])
        .accessibilityIdentifier("ml-library-sections")
    }

    @ViewBuilder private var pieces: some View {
        // Nothing opened yet (the first launch, B-99): «Недавние» is not there.
        if !library.recentItems.isEmpty {
            row(.clock, text["polkaLibrary.recent"], count: library.recentItems.count, chosen: browser.recentShown) { browser.showRecent() }
        }
        if !library.entries.isEmpty {
            row(.stopka, text["polkaStack.title"], count: onStack, chosen: browser.stackShown) { browser.showStack() }
        }
        row(.stack, text["polkaLibrary.all"], count: library.entries.count, chosen: browser.allShown) { browser.showAll() }
        PolkaSectionRow(sign: .classics, title: text["polkaLibrary.classics"], count: StarterPieces.all.count, chosen: browser.classicsShown) {
            browser.showClassics()
            chosen()
        }
        .accessibilityLabel(text.format("polkaLibrary.section.spoken", text["polkaLibrary.classics"], String(StarterPieces.all.count)))
    }

    @ViewBuilder private var tagsAndSelections: some View {
        HStack(spacing: PolkaSpace.sm) {
            heading(text["polkaLibrary.tagsAndSelections"])
            Spacer(minLength: 0)
            if !library.tags.isEmpty { allTags }
        }
        ForEach(LibraryShelf.columnTags(library.tagsByUse, chosen: browser.onlyTag), id: \.self) { tag in
            row(.tag, tag, count: PolkaLibraryList.tagged(tag, in: library.entries), chosen: browser.onlyTag == tag) { browser.showTag(tag) }
        }
        ForEach(browser.selections) { selection in
            row(.filter, selection.name, count: browser.selectionCounts[selection.name] ?? 0,
                chosen: browser.shownSelection == selection) { browser.showSelection(selection) }
                .contextMenu {
                    Button(role: .destructive) { browser.deleteSelection(selection) } label: {
                        Label { Text(text["polkaLibrary.selections.delete"]) } icon: { PolkaIcon(.trash) }
                    }
                }
                .accessibilityAction(named: text["polkaLibrary.selections.delete"]) { browser.deleteSelection(selection) }
        }
        row(.mtag, text["polkaLibrary.labels"], count: nil, chosen: browser.labelsShown) { browser.showLabels() }
    }

    /// «Все · 14» at the end of the tags' name: all of them, to rename and merge.
    private var allTags: some View {
        Button {
            ask(.allTags)
            chosen()
        } label: {
            Text(text.format("polkaLibrary.tags.allLine", String(library.tags.count))).polkaText(PolkaType.shelfLabel)
                .foregroundStyle(PolkaColor.textMuted)
                .padding(.horizontal, PolkaSpace.sm)
                .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(text.format("polkaLibrary.section.spoken", text["polkaLibrary.tags.all"], String(library.tags.count)))
    }

    /// «Новый плейлист» (B-99), which L2-01 leaves out: there is no other way to make an empty one.
    private var newPlaylist: some View {
        Button {
            ask(.newPlaylist)
            chosen()
        } label: {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(.plus)
                Text(text["polkaLibrary.details.newPlaylist"]).polkaText(PolkaType.labelSm).multilineTextAlignment(.leading)
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
    }

    /// What a group of the column is of, under its name.
    private func caption(_ line: String) -> some View {
        Text(line)
            .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaSpace.sm)
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .polkaText(PolkaType.shelfLabel)
            .foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.touchMin)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(_ icon: PolkaIconName, _ title: String, count: Int?, chosen: Bool, _ show: @escaping () -> Void) -> some View {
        PolkaSectionRow(icon: icon, title: title, count: count, chosen: chosen) {
            show()
            self.chosen()
        }
        .accessibilityLabel(count.map { text.format("polkaLibrary.section.spoken", title, String($0)) } ?? title)
    }
}

/// A row of a column of sections (the library's, the settings'): its icon, its name and how many it holds; the one shown
/// filled `band` in an `edge` frame, its words still `ink`, and read as selected (kit, «Весь холст…»; L2-01, B-97).
struct PolkaSectionRow: View {
    var icon: PolkaIconName?
    /// The canvas's sign where the kit has no icon.
    var sign: PolkaSignName?
    let title: String
    var count: Int?
    let chosen: Bool
    let show: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        Button(action: show) {
            HStack(spacing: PolkaSpace.md) {
                if let icon { PolkaIcon(icon) }
                if let sign { PolkaSign(sign, size: CGSize(width: PolkaMeasure.iconMedium, height: PolkaMeasure.iconMedium)) }
                Text(title).polkaText(PolkaType.labelSm).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                if let count {
                    Text(String(count)).polkaText(PolkaType.small).monospacedDigit()
                        .foregroundStyle(PolkaColor.textMuted)
                }
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin)
            .background(chosen ? PolkaColor.band : Color.clear, in: shape)
            .overlay { shape.strokeBorder(chosen ? PolkaColor.edge : Color.clear, lineWidth: PolkaMeasure.placeEdge) }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .polkaSelected(chosen)
    }
}

/// The section's action beside the search (kit rules, «Библиотека: плотный список»: «+ Добавить» 130×46; «Сделать стопкой»
/// of a playlist, B-100), in the main button's colours (`ink` with `paper` on it, so in the dark theme a light button;
/// `state.primary-pressed` under the finger), or a normal one's beside another; not `worded` (under 640), a square with its icon.
struct PolkaLibraryMainButton: View {
    let sign: PolkaMoreItem.Sign
    let words: String
    let spoken: String
    var worded = true
    var isMain = true
    let act: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: act) {
            HStack(spacing: PolkaSpace.sm) {
                sign.drawn(PolkaMeasure.iconMedium)
                if worded { title(large: typeSize.isAccessibilitySize) }
            }
            .padding(.horizontal, worded ? PolkaSpace.lg : 0)
            .frame(minWidth: worded ? PolkaLibraryMeasure.addWidth : PolkaLibraryMeasure.searchHeight, minHeight: PolkaLibraryMeasure.searchHeight)
        }
        .buttonStyle(Look(isMain: isMain))
        .accessibilityLabel(spoken)
        .help(spoken)
    }

    /// In one line, or at the accessibility sizes in as many as they take.
    private func title(large: Bool) -> some View {
        Text(words).polkaText(PolkaType.label).lineLimit(large ? nil : 1).fixedSize(horizontal: !large, vertical: true)
    }

    private struct Look: PolkaPressable {
        let isMain: Bool

        func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
            return label
                .foregroundStyle(!state.enabled ? PolkaColor.nodata : isMain ? PolkaColor.paper : PolkaColor.ink)
                .background(fill(state), in: shape)
                .overlay {
                    if !state.enabled || !isMain {
                        shape.strokeBorder(state.enabled ? PolkaColor.controlBorder : PolkaColor.hair, lineWidth: PolkaMeasure.controlBorderWidth)
                    }
                }
                .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
        }

        private func fill(_ state: PolkaControlState) -> Color {
            guard isMain, state.enabled else { return state.pressed ? state.pressFill : PolkaColor.paper }
            return state.pressed ? PolkaColor.statePrimaryPressed : PolkaColor.ink
        }
    }
}

/// The foot of the library's column (canvas AC-03): the account's button, by its words alone, at the left of «Настройки»;
/// above it with text larger than the usual, where the words of the two do not fit beside each other.
struct PolkaLibraryFoot: View {
    let text: UIText
    /// A row was touched (portrait closes the column).
    let chosen: () -> Void
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var windows: PolkaAccountWindows
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let rows = typeSize > .large ? AnyLayout(VStackLayout(spacing: PolkaSpace.xs)) : AnyLayout(HStackLayout(spacing: PolkaSpace.xs))
        rows {
            if account.isAvailable {
                let standing = PolkaAccountStanding(account)
                PolkaSectionRow(icon: .user, title: standing.title(text), chosen: false) {
                    windows.open(account)
                    chosen()
                }
                .accessibilityLabel(standing.spoken(text))
                .accessibilityIdentifier("ml-library-account")
            }
            PolkaSectionRow(icon: .gear, title: text["polkaLibrary.settings"], chosen: false) {
                windows.openSettings()
                chosen()
            }
        }
    }
}
