import SwiftUI

/// The library's column of sections (kit rules, «Области»: 304 wide; canvas B-12, B-58, B-99): «Библиотека» with «Добавить
/// пьесу», then «Недавние» and «Все пьесы», the playlists and the tags, each with its count. The section shown is marked
/// as anything chosen is in «Лист на пюпитре» (kit, «Весь холст…»; canvas L2-01, B-99 of 21.12): a row filled `band` in
/// an `edge` frame, its words still `ink`, and read as selected. Under the playlists «Новый плейлист»
/// (B-99); «Места» with «Метки приёмов» (T-03), apart from the tags; of the tags the three most used (`LibraryShelf.columnTags`; brief 7.22, item 5) and under them «Все теги · 14:
/// переименовать, слить» (B-58), then the saved selections («Подборки», each
/// deleted from its context menu) and «Не пьесы»: «Мои наблюдения» (B-155), «Справка» and «Играть поверх» coming
/// with their screens; at the foot the account and «Настройки» (PolkaLibraryFoot, AC-03). In portrait the same
/// column opens from «Разделы» (P-05).
struct PolkaLibrarySections: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let text: UIText
    /// The header with its title and «Добавить пьесу» (landscape); in portrait the screen's bar holds them.
    var header = true
    let add: () -> Void
    let ask: (PolkaLibraryAsking) -> Void
    /// A section was chosen (portrait closes the column).
    var chosen: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                if header { PolkaLibraryTitleRow(title: text["polkaLibrary.title"], text: text, add: add) }
                // Nothing opened yet (the first launch, B-99): «Недавние» is not there.
                if !library.continuing.isEmpty {
                    row(.clock, text["polkaLibrary.recent"], count: library.continuing.count,
                        chosen: browser.recentShown) { browser.showRecent() }
                }
                row(.stack, text["polkaLibrary.all"], count: library.entries.count,
                    chosen: !browser.recentShown && browser.listsPieces && browser.onlyTag == nil && browser.onlyPlaylist == nil
                        && browser.shownSelection == nil) {
                        browser.showAll()
                    }
                overline(text["polkaLibrary.playlists"])
                if library.shelfPlaylists.isEmpty {
                    caption(text["polkaLibrary.playlists.none"])
                }
                ForEach(library.shelfPlaylists, id: \.id) { playlist in
                    row(.list, playlist.name, count: LibraryGroup.of(playlist, library.entries).count,
                        chosen: browser.onlyPlaylist == playlist.name) { browser.showPlaylist(playlist.name) }
                }
                if library.playlistsEditable { textButton(text["polkaLibrary.details.newPlaylist"], icon: .plus) { ask(.newPlaylist) } }
                if !library.tags.isEmpty {
                    overline(text["polkaLibrary.tags"])
                    caption(text["polkaLibrary.tags.line"])
                    ForEach(LibraryShelf.columnTags(library.tagsByUse, chosen: browser.onlyTag), id: \.self) { tag in
                        row(.tag, tag, count: PolkaLibraryList.tagged(tag, in: library.entries),
                            chosen: browser.onlyTag == tag) { browser.showTag(tag) }
                    }
                    textButton(text.format("polkaLibrary.tags.allLine", String(library.tags.count)), icon: nil) { ask(.allTags) }
                }
                places
                selections
                notPieces
            }
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PolkaLibraryFoot(text: text, chosen: chosen)
                .padding(.horizontal, PolkaSpace.md)
                .padding(.vertical, PolkaSpace.sm)
                .background(PolkaColor.surface2)
        }
        .background(PolkaColor.surface2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaLibrary.sections"])
        .accessibilityIdentifier("ml-library-sections")
    }

    /// «Места» (canvas T-03; brief 6.8.2 item 10), apart from the tags, which are of a piece whole: «Метки приёмов»,
    /// with no number beside it.
    @ViewBuilder private var places: some View {
        overline(text["polkaLibrary.places"])
        caption(text["polkaLibrary.places.line"])
        row(.mtag, text["polkaLibrary.labels"], count: nil, chosen: browser.labelsShown) { browser.showLabels() }
    }

    /// «Подборки»: each saved selection with how many pieces it finds now.
    @ViewBuilder private var selections: some View {
        if !browser.selections.isEmpty {
            overline(text["polkaLibrary.selections"])
            ForEach(browser.selections) { selection in
                row(.search, selection.name, count: browser.selectionCounts[selection.name] ?? 0,
                    chosen: browser.shownSelection == selection) { browser.showSelection(selection) }
                    .contextMenu {
                        Button(role: .destructive) { browser.deleteSelection(selection) } label: {
                            Label { Text(text["polkaLibrary.selections.delete"]) } icon: { PolkaIcon(.trash) }
                        }
                    }
                    .accessibilityAction(named: text["polkaLibrary.selections.delete"]) { browser.deleteSelection(selection) }
            }
        }
    }

    /// «Не пьесы» (B-58, B-155): «Мои наблюдения», with no number beside it. «Справка» and «Играть поверх» of the canvas
    /// are not here until their screens are: a row always opens something.
    @ViewBuilder private var notPieces: some View {
        overline(text["polkaLibrary.notPieces"])
        row(.draft, text["polkaLibrary.observations"], count: nil, chosen: browser.observationsShown) { browser.showObservations() }
    }

    /// A text button of the column (B-58's «Все теги», B-99's «Новый плейлист»).
    private func textButton(_ title: String, icon: PolkaIconName?, _ action: @escaping () -> Void) -> some View {
        Button {
            action()
            chosen()
        } label: {
            HStack(spacing: PolkaSpace.sm) {
                if let icon { PolkaIcon(icon, size: PolkaMeasure.iconMedium) }
                Text(title).polkaText(PolkaType.labelSm).multilineTextAlignment(.leading)
            }
            .foregroundStyle(icon == nil ? PolkaColor.textMuted : PolkaColor.ink)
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

    private func overline(_ title: String) -> some View {
        Text(title)
            .polkaText(PolkaType.overline)
            .foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.top, PolkaSpace.lg)
            .padding(.bottom, PolkaSpace.xs)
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
    let icon: PolkaIconName
    let title: String
    var count: Int?
    let chosen: Bool
    let show: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        Button(action: show) {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(icon)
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

/// «Библиотека» in `display` and «Добавить пьесу», a dark square of 44 with its plus (canvas B-12, B-99, P-05).
struct PolkaLibraryTitleRow: View {
    let title: String
    let text: UIText
    let add: () -> Void

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            Text(title).polkaText(PolkaType.display).foregroundStyle(PolkaColor.ink).lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            PolkaLibraryAddButton(text: text, add: add)
        }
        .padding(.leading, PolkaSpace.sm)
        .frame(minHeight: PolkaSize.topbar)
    }
}

/// «Добавить пьесу»: the plus in the main button's colours (kit rules: `ink` with `paper` on it, so in the dark theme a
/// light button, not a black one lost on the dark column; `state.primary-pressed` under the finger), 44 square, corners
/// `radius.md`. It stays the kit's dark main button in «Лист на пюпитре» too (canvas B-12 of 21.12; tokens rev 52,
/// `ledge`: «основная тёмная кнопка»).
struct PolkaLibraryAddButton: View {
    let text: UIText
    let add: () -> Void

    var body: some View {
        Button(action: add) {
            PolkaIcon(.plus, size: PolkaMeasure.iconLarge)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(Look())
        .accessibilityLabel(text["polkaLibrary.add"])
        .help(text["polkaLibrary.add"])
    }

    private struct Look: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            PolkaStateReader(pressed: configuration.isPressed) { state in
                let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
                configuration.label
                    .foregroundStyle(PolkaColor.paper)
                    .background(state.pressed ? PolkaColor.statePrimaryPressed : PolkaColor.ink, in: shape)
                    .contentShape(shape)
                    .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
            }
        }
    }
}

/// The foot of the library's column (canvas AC-03): the account's button, by its words alone, at the left of «Настройки»;
/// above it at the accessibility sizes of text, where the two do not fit beside each other.
struct PolkaLibraryFoot: View {
    let text: UIText
    /// A row was touched (portrait closes the column).
    let chosen: () -> Void
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var windows: PolkaAccountWindows
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let rows = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: PolkaSpace.xs)) : AnyLayout(HStackLayout(spacing: PolkaSpace.xs))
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
