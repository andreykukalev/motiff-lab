import SwiftUI

/// What stands over the library's list (kit rules, «Библиотека: плотный список», «Над списком»; canvas L2-01, L2-02, L2-04,
/// B-59, B-60, B-142, B-143): the section's title in `display` with its count, the search and «+ Добавить», at a playlist
/// also «Сделать стопкой» with the choice under it (B-100, SP-04), in «Стопка» «Играть с листа» in their place (SP-03). Where the
/// column of sections has no room (portrait, a narrow window) «Разделы», which opens it, and the sections most gone to
/// as tabs (`PolkaLibraryTabs`). Over the pieces a row of plates: the order, a line, the filters and, at the end,
/// «Выбрать» (B-58); narrower than 640 the filters wait behind «Отбор» (L2-04). While the search or a filter narrows the
/// pieces, one line under the row says how many are found of all and where (`PolkaLibraryFoundLine`); while pieces are
/// chosen, their bar stands there. «Недавние» and «Классика» have no row of plates (IN-42, IN-45), «Метки приёмов» and
/// «Мои наблюдения» no search. A row wider than its room is scrolled sideways (`row`).
struct PolkaLibraryTop: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let wide: Bool
    let narrow: Bool
    let title: String
    let count: Int?
    let text: UIText
    /// «Разделы»: the column opened over the list.
    let sections: () -> Void
    let add: () -> Void
    let ask: (PolkaLibraryAsking) -> Void
    /// Enter in the search opens the first piece found.
    var open: (LibraryEntry) -> Void = { _ in }
    var toStack: PolkaLibraryToStack?
    @State private var filtersOpen = false
    /// The choice of what «Сделать стопкой» does with the stack there is stands under the heading.
    @State private var asksOfStack = false
    /// The window leaves the title less room beside the search than «+ Добавить» takes: the search stands under it.
    @State private var stacked = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.polkaSightInTurn) private var sight

    /// Whether something can be searched: a library with pieces in it.
    private var searches: Bool { browser.searches && !library.entries.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            heading
            if asksOfStack, let making {
                PolkaLibraryStackChoice(stack: making.to.stack, to: making.to, playlist: making.playlist, stacked: narrow || typeSize.isAccessibilitySize) {
                    asksOfStack = false
                }
            }
            if !wide { PolkaLibraryTabs(library: library, browser: browser, text: text, sections: sections) }
            if browser.listsPieces && !browser.recentShown && !library.entries.isEmpty {
                row
                if browser.chosen != nil {
                    let chosen = browser.chosenPieces
                    PolkaLibraryChoosingBar(count: chosen.count, playlists: library.playlistsEditable, text: text,
                                            tag: { ask(.tagPieces(chosen)) }, playlist: { ask(.playlistPieces(chosen)) },
                                            stack: toStack == nil ? nil : putOnStack,
                                            delete: { ask(.delete(chosen)) }, done: { browser.choose(false) })
                } else if browser.tellsFound {
                    PolkaLibraryFoundLine(library: library, browser: browser, stacked: narrow || typeSize.isAccessibilitySize,
                                          text: text) { ask(.saveSelection) }
                }
            }
        }
        .onGeometryChange(for: Bool.self) {
            $0.size.width < PolkaLibraryMeasure.searchWidth + PolkaLibraryMeasure.searchHeight + PolkaLibraryMeasure.addWidth + 2 * PolkaSpace.md
        } action: { stacked = $0 }
        .onChange(of: browser.shownPlaylist?.id) { _, _ in asksOfStack = false }
        .polkaCatches()
    }

    /// The playlist that can be made the stack: the one the title names, with a piece of it on this iPad.
    private var making: (to: PolkaLibraryToStack, playlist: ShelfPlaylist)? {
        guard let toStack, let playlist = browser.shownPlaylist, toStack.stack.offer(playlist) != .nothing else { return nil }
        return (toStack, playlist)
    }

    private func putOnStack() {
        toStack?.put(browser.chosenInOrder)
        browser.choose(false)
    }

    @ViewBuilder private var heading: some View {
        // By the filter, not by what is typed: the field stays the same one under the keyboard.
        if searches && (stacked || typeSize.isAccessibilitySize || (narrow && library.query.playlist != nil)) {
            titleAndAdd { EmptyView() }
            search
        } else {
            titleAndAdd { if searches { search.frame(maxWidth: PolkaLibraryMeasure.searchWidth) } }
        }
    }

    private func titleAndAdd<Middle: View>(@ViewBuilder middle: () -> Middle) -> some View {
        let under = making != nil && Self.standsUnder(narrow: narrow, stacked: stacked, typeSize)
        let layout = under ? AnyLayout(VStackLayout(alignment: .leading, spacing: PolkaSpace.sm)) : AnyLayout(HStackLayout(spacing: PolkaSpace.md))
        return layout {
            HStack(spacing: PolkaSpace.md) {
                PolkaLibraryTitle(title: title, count: count, lines: 2)
                Spacer(minLength: 0)
                middle()
                if !browser.stackShown {
                    // Beside «Сделать стопкой» its plus alone and white, for the title to keep its room.
                    PolkaLibraryMainButton(sign: .icon(.plus), words: text["polkaLibrary.starter.add"], spoken: text["polkaLibrary.add"],
                                           worded: making == nil && !narrow && !typeSize.isAccessibilitySize, isMain: making == nil, act: add)
                } else if let sight, sight.start != nil {
                    PolkaLibraryMainButton(sign: .canvas(.sightReading), words: text["polkaStack.sightReading"], spoken: text["polkaStack.sightReading"],
                                           worded: !narrow && !typeSize.isAccessibilitySize) { sight.begin(refused: open) }
                        .accessibilityIdentifier("ml-library-stack-sight")
                }
            }
            if let making {
                PolkaLibraryMakeStack(stack: making.to.stack, to: making.to, playlist: making.playlist, asks: $asksOfStack)
            }
        }
    }

    /// Whether «Сделать стопкой» stands under the title, which has no room beside it: in a third of the screen, or in large words.
    static func standsUnder(narrow: Bool, stacked: Bool, _ size: DynamicTypeSize) -> Bool {
        size.isAccessibilitySize || stacked || (narrow && size > .xLarge)
    }

    private var search: some View {
        PolkaSearchField(search: $library.query.search, text: text, prompt: narrow ? "polkaLibrary.search.narrow" : "polkaLibrary.search",
                         height: PolkaLibraryMeasure.searchHeight) {
            Task { if let first = await browser.firstFound() { open(first) } }
        }
        .polkaWindowTones()
    }

    /// The row of plates, one line that is scrolled sideways where it has no room for the filters (design/polka/behavior.ru.md,
    /// part 3, «Чтение, скорость, библиотека», 9); «Выбрать» stays at its end (E-polka-library-8). At the accessibility
    /// sizes, and in a narrow window with no room for its three, every plate goes where it finds room.
    @ViewBuilder private var row: some View {
        if typeSize.isAccessibilitySize {
            loose
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) {
                    plates
                    Spacer(minLength: 0)
                    chooseButton
                }
                if narrow { loose } else { scrolled }
            }
        }
    }

    private var loose: some View {
        PolkaFlow(spacing: PolkaSpace.sm) {
            order
            filters
            chooseButton
        }
    }

    private var scrolled: some View {
        HStack(spacing: PolkaSpace.sm) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: PolkaSpace.sm) { plates }
            }
            .polkaScrollsInBar()
            // The plates' shadow is not cut at the row's edge.
            .scrollClipDisabled()
            .mask { Rectangle().padding(.vertical, -PolkaSpace.sm) }
            chooseButton
        }
    }

    @ViewBuilder private var plates: some View {
        order
        Rectangle().fill(PolkaColor.line).frame(width: PolkaSize.lineWidth, height: PolkaMeasure.iconLarge).accessibilityHidden(true)
        filters
    }

    private var order: some View { PolkaLibraryOrder(sort: $library.query.order, ofPlaylist: library.query.playlist != nil, text: text) }

    @ViewBuilder private var filters: some View {
        if narrow { filtersButton } else { PolkaLibraryFilters(library: library, checks: browser.checks, text: text) }
    }

    /// «Отбор» (L2-04): the filters in a popover, the button in the app's colours while a filter narrows the
    /// pieces.
    private var filtersButton: some View { // E-polka-library-5
        Button { filtersOpen = true } label: {
            Label { Text(text["polkaLibrary.filters"]) } icon: { PolkaIcon(.tools, size: PolkaMeasure.iconMedium) }
        }
        .buttonStyle(PolkaOvalStyle(on: browser.filtered))
        .polkaSelected(browser.filtered)
        .accessibilityValue(browser.filtered ? text["polkaLibrary.filters.on"] : "")
        .polkaPopover(isPresented: $filtersOpen) { PolkaLibraryFiltersPopover(library: library, browser: browser, text: text) { filtersOpen = false } }
    }

    /// «Выбрать» (B-58): several pieces chosen, to put a tag on, add to a playlist or delete at once.
    @ViewBuilder private var chooseButton: some View {
        if browser.chosen == nil && browser.list.found > 0 {
            Button(text["polkaLibrary.choose"]) { browser.choose(true) }
                .buttonStyle(PolkaOvalStyle())
                .fixedSize()
                .accessibilityHint(text["polkaLibrary.choose.hint"])
        }
    }
}

/// The sections most gone to, one tap away where the column is not in view (kit rules, «Ширины»; canvas L2-02, L2-04,
/// IN-42): «Разделы», which opens the column, then on a `track` that scrolls to the screen's edge «Недавние», «Стопка», «Все пьесы»,
/// «Классика» and the playlists, the one shown on `paper`.
private struct PolkaLibraryTabs: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let text: UIText
    let sections: () -> Void

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            Button(action: sections) {
                Label { Text(text["polkaLibrary.sections"]) } icon: { PolkaIcon(.sidebar, size: PolkaMeasure.iconMedium) }
            }
            .buttonStyle(PolkaOvalStyle())
            .fixedSize()
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) { tabs }
                        .padding(PolkaLibraryMeasure.tabsInset)
                        .padding(.trailing, PolkaSpace.lg)
                }
                .polkaScrollsInBar()
                .background(PolkaColor.track, in: UnevenRoundedRectangle(topLeadingRadius: PolkaRadius.lg, bottomLeadingRadius: PolkaRadius.lg))
                .onChange(of: shown, initial: true) { _, shown in if let shown { proxy.scrollTo(shown) } }
            }
            .padding(.trailing, -PolkaSpace.lg)
        }
    }

    @ViewBuilder private var tabs: some View {
        if !library.recentItems.isEmpty {
            tab(.recent, text["polkaLibrary.recent"], browser.showRecent) { PolkaIcon(.clock, size: PolkaMeasure.iconMedium) }
        }
        if !library.entries.isEmpty {
            tab(.stack, text["polkaStack.title"], browser.showStack) { PolkaIcon(.stopka, size: PolkaMeasure.iconMedium) }
        }
        tab(.all, text["polkaLibrary.all"], browser.showAll) { PolkaIcon(.stack, size: PolkaMeasure.iconMedium) }
        tab(.classics, text["polkaLibrary.classics"], browser.showClassics) {
            PolkaSign(.classics, size: CGSize(width: PolkaMeasure.iconMedium, height: PolkaMeasure.iconMedium))
        }
        ForEach(library.shelfPlaylists, id: \.id) { playlist in
            tab(.playlist(playlist.name), playlist.name, { browser.showPlaylist(playlist.name) }) { PolkaIcon(.list, size: PolkaMeasure.iconMedium) }
        }
    }

    private enum Tab: Hashable {
        case recent, stack, all, classics, playlist(String)
    }

    /// The tab of what shows now; nil for a tag, a selection, the labels or the observations, which only the column names.
    private var shown: Tab? {
        if browser.recentShown { return .recent }
        if browser.stackShown { return .stack }
        if browser.classicsShown { return .classics }
        if let playlist = browser.onlyPlaylist { return .playlist(playlist) }
        return browser.allShown ? .all : nil
    }

    private func tab<Icon: View>(_ tab: Tab, _ title: String, _ show: @escaping () -> Void, @ViewBuilder icon: () -> Icon) -> some View {
        let on = tab == shown
        return Button(action: show) {
            HStack(spacing: PolkaSpace.sm) {
                icon()
                Text(title).polkaText(on ? PolkaType.preset : PolkaType.cardComposer).lineLimit(1)
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.md)
            .frame(minHeight: PolkaSize.touchMin)
            .background { if on { RoundedRectangle(cornerRadius: PolkaRadius.md).fill(PolkaColor.paper).polkaShadow(PolkaShadow.pill) } }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .polkaSelected(on)
        .id(tab)
    }
}

/// The line under the filters while they or the search narrow the pieces (canvas B-59): how many are found and where, and
/// as words at its end «Сохранить отбор» (kept by name, it updates itself; not offered for a selection already saved)
/// and «Сбросить», the search and the filters cleared at once; `stacked`, the words stand under the line.
struct PolkaLibraryFoundLine: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let stacked: Bool
    let text: UIText
    let save: () -> Void

    var body: some View {
        let line = Text(PolkaLibraryFoundWords.line(browser.list, library.query, text))
            .polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
            .frame(maxWidth: .infinity, alignment: .leading)
        if stacked {
            VStack(alignment: .leading, spacing: 0) {
                line
                // The words stand on the line's edge, their touch room reaches outside it.
                PolkaFlow(spacing: 0) { words }.padding(.leading, -PolkaSpace.md)
            }
        } else {
            HStack(spacing: 0) {
                line
                words.fixedSize()
            }
        }
    }

    @ViewBuilder private var words: some View {
        if browser.shownSelection == nil {
            word("polkaLibrary.selections.save", .filter, save)
                .accessibilityHint(text["polkaLibrary.selections.save.line"])
        }
        word("polkaLibrary.clearAll", .x, browser.clearAll)
    }

    private func word(_ key: String, _ icon: PolkaIconName, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { Text(text[key]) } icon: { PolkaIcon(icon, size: PolkaMeasure.iconSmall) }
                .polkaText(PolkaType.label)
                .padding(.horizontal, PolkaSpace.md)
                .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
    }
}

/// «5 из 214. Найдено по названию, композитор Фредерик Шопен.» (canvas B-59): how many of all, then, for a search, where
/// its words were found and the filters that narrow it. Narrowed to PDFs without notes, how many of them are checked:
/// «61 из 214, проверено 58», «34 из 214, проверены все» (canvas L2-07, L2-08).
enum PolkaLibraryFoundWords {
    static func line(_ list: PolkaLibraryList, _ query: LibraryQuery, _ text: UIText) -> String {
        let head = found(list, text)
        guard !list.matchedBy.isEmpty else { return head }
        let fields = list.matchedBy.map { text["polkaLibrary.foundBy." + $0.rawValue] }.joined(separator: ", ")
        var parts = [text.format("polkaLibrary.foundBy", fields)]
        if let composer = query.composer { parts.append(text.format("polkaLibrary.foundWith", text["polkaLibrary.composer"], composer)) }
        if let tag = query.tag { parts.append(text.format("polkaLibrary.foundWith", text["polkaLibrary.tag"], tag)) }
        if let playlist = query.playlist { parts.append(text.format("polkaLibrary.foundWith", text["polkaLibrary.playlist"], playlist)) }
        if let material = query.material { parts.append(text.format("polkaLibrary.foundWith.material", material.value(text))) }
        return head + (list.checked == nil ? " " : ". ") + parts.joined(separator: ", ") + "."
    }

    private static func found(_ list: PolkaLibraryList, _ text: UIText) -> String {
        let (found, total) = (String(list.found), String(list.total))
        guard let checked = list.checked else { return text.format("polkaLibrary.found", found, total) }
        if checked.isAll { return text.format("polkaLibrary.found.checkedAll", found, total) }
        return text.format("polkaLibrary.found.checked", found, total, String(checked.done))
    }
}

/// The section's title in `display` and its count beside it.
struct PolkaLibraryTitle: View {
    let title: String
    /// How many it holds; nil for a section that shows no number («Метки приёмов»).
    let count: Int?
    var lines = 1

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            Text(title).polkaText(PolkaType.display).foregroundStyle(PolkaColor.ink).lineLimit(lines)
                .accessibilityAddTraits(.isHeader)
            if let count {
                Text(String(count)).polkaText(PolkaType.label).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }
}
