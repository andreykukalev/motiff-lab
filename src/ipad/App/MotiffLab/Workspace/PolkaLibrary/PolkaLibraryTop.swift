import SwiftUI

/// What stands over the library's list (canvas B-12, B-58, B-59, B-60, P-05): in landscape the section's title in
/// `display` with its count, the search at the end and, over the pieces, the order; under them the filters and, while
/// they or the search narrow the pieces, how many are found of all and where («5 из 214. Найдено по названию, композитор
/// Фредерик Шопен.», B-59). «Выбрать» follows the order (B-58); while pieces are chosen its bar stands under the filters.
/// «Подробно / Кратко» ends the filters' row (kit rules; L2-01, L2-06), for «Недавние» too. In portrait the bar holds the
/// title, so the search takes the width and the order, the filters and the look scroll sideways under it (L2-02),
/// «Сбросить всё» and «Выбрать» beside them at the end; narrower than 640 the filters wait behind «Отбор» (L2-04).
struct PolkaLibraryTop: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let wide: Bool
    let narrow: Bool
    let title: String
    let count: Int
    let text: UIText
    let ask: (PolkaLibraryAsking) -> Void
    @State private var filtersOpen = false

    private var pieces: Bool { !browser.recentShown }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if wide {
                HStack(spacing: PolkaSpace.md) {
                    PolkaLibraryTitle(title: title, count: count)
                    Spacer(minLength: PolkaSpace.md)
                    PolkaSearchField(search: $library.query.search, text: text)
                        .frame(maxWidth: PolkaMeasure.librarySearchWidth)
                    if pieces {
                        PolkaLibraryOrder(sort: $library.query.sort, text: text)
                        chooseButton
                    }
                }
                HStack(spacing: PolkaSpace.sm) {
                    if pieces { filters(clearsAll: true) }
                    Spacer(minLength: PolkaSpace.sm)
                    look
                }
            } else {
                PolkaSearchField(search: $library.query.search, text: text)
                HStack(spacing: PolkaSpace.sm) {
                    // L2-02's order: «Порядок», the filters, the look; the row scrolls when they run past the edge (P-05).
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: PolkaSpace.sm) {
                            if pieces {
                                PolkaLibraryOrder(sort: $library.query.sort, text: text)
                                if narrow { filtersButton } else { filters(clearsAll: false) }
                            }
                            look
                        }
                    }
                    // Outside the row that scrolls, so the screen's edge never cuts it to its «×» (S18 of the 1.22 check),
                    // and «Выбрать» at the right end (L2-02).
                    if pieces && !narrow && library.query.narrows { PolkaLibraryClearAll(browser: browser, text: text) }
                    if pieces { chooseButton }
                }
            }
            if pieces, browser.chosen != nil {
                let chosen = browser.chosenPieces
                PolkaLibraryChoosingBar(count: chosen.count, playlists: library.playlistsEditable, text: text,
                                        tag: { ask(.tagPieces(chosen)) }, playlist: { ask(.playlistPieces(chosen)) },
                                        delete: { ask(.delete(chosen)) }, done: { browser.choose(false) })
            } else if pieces && library.query.narrows && browser.list.found > 0 {
                Text(PolkaLibraryFoundWords.line(browser.list, library.query, text))
                    .polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
            }
        }
    }

    private func filters(clearsAll: Bool) -> some View {
        PolkaLibraryFilters(library: library, browser: browser, text: text, clearsAll: clearsAll, saveSelection: { ask(.saveSelection) })
    }

    /// «Отбор» (L2-04): the filters in a popover, the button in the kit's selected look while one narrows the pieces.
    private var filtersButton: some View { // E-polka-library-5
        Button { filtersOpen = true } label: {
            Label { Text(text["polkaLibrary.filters"]) } icon: { PolkaIcon(.tools, size: PolkaMeasure.iconMedium) }
        }
        .buttonStyle(.polka(.normal))
        .polkaSelected(browser.filtered)
        .accessibilityValue(browser.filtered ? text["polkaLibrary.filters.on"] : "")
        .polkaPopover(isPresented: $filtersOpen) {
            PolkaLibraryFilters(library: library, browser: browser, text: text, axis: .vertical, saveSelection: {
                filtersOpen = false
                ask(.saveSelection)
            })
        }
    }

    /// «Подробно / Кратко» (kit rules: kept on this iPad, `PolkaLibraryBrowser.look`).
    private var look: some View {
        PolkaSegments(name: text["polkaLibrary.look"], options: [
            PolkaOption(value: PolkaLibraryBrowser.Look.detailed, title: text["polkaLibrary.look.detailed"]),
            PolkaOption(value: PolkaLibraryBrowser.Look.brief, title: text["polkaLibrary.look.brief"]),
        ], selection: $browser.look)
        .fixedSize()
    }

    /// «Выбрать» (B-58): several pieces chosen, to put a tag on, add to a playlist or delete at once. As high as the
    /// dropdowns it stands with (kit rules: no buttons of different heights in one row).
    @ViewBuilder private var chooseButton: some View {
        if browser.chosen == nil && browser.list.found > 0 {
            Button(text["polkaLibrary.choose"]) { browser.choose(true) }
                .buttonStyle(.polka(.normal))
                .accessibilityHint(text["polkaLibrary.choose.hint"])
        }
    }
}

/// «5 из 214. Найдено по названию, композитор Фредерик Шопен.» (canvas B-59): how many of all, then, for a search, where
/// its words were found and the filters that narrow it.
enum PolkaLibraryFoundWords {
    static func line(_ list: PolkaLibraryList, _ query: LibraryQuery, _ text: UIText) -> String {
        let head = text.format("polkaLibrary.found", String(list.found), String(list.total))
        guard !list.matchedBy.isEmpty else { return head }
        let fields = list.matchedBy.map { text["polkaLibrary.foundBy." + $0.rawValue] }.joined(separator: ", ")
        var parts = [text.format("polkaLibrary.foundBy", fields)]
        if let composer = query.composer { parts.append(text.format("polkaLibrary.foundWith", text["polkaLibrary.composer"], composer)) }
        if let tag = query.tag { parts.append(text.format("polkaLibrary.foundWith", text["polkaLibrary.tag"], tag)) }
        if let playlist = query.playlist { parts.append(text.format("polkaLibrary.foundWith", text["polkaLibrary.playlist"], playlist)) }
        if query.withoutNotes { parts.append(text["polkaLibrary.foundWith.withoutNotes"]) }
        return head + " " + parts.joined(separator: ", ") + "."
    }
}

/// The section's title in `display` and its count beside it.
struct PolkaLibraryTitle: View {
    let title: String
    /// How many it holds; nil for a section that shows no number («Метки приёмов»).
    let count: Int?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            Text(title).polkaText(PolkaType.display).foregroundStyle(PolkaColor.ink).lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            if let count {
                Text(String(count)).polkaText(PolkaType.label).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The library's bar in portrait (P-05): «Разделы», which opens the column of sections, the section's title and count,
/// and «Добавить пьесу» at the end, over a `line` rule.
struct PolkaLibraryPortraitBar: View {
    let title: String
    let count: Int?
    let text: UIText
    let sections: () -> Void
    let add: () -> Void

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            Button(action: sections) {
                Label { Text(text["polkaLibrary.sections"]) } icon: { PolkaIcon(.list, size: PolkaMeasure.iconMedium) }
            }
            .buttonStyle(.polka(.normal))
            PolkaLibraryTitle(title: title, count: count)
            Spacer(minLength: 0)
            PolkaLibraryAddButton(text: text, add: add)
        }
        .frame(minHeight: PolkaSize.topbar)
        .padding(.vertical, PolkaSpace.xs)
        .overlay(alignment: .bottom) { PolkaRule() }
    }
}
