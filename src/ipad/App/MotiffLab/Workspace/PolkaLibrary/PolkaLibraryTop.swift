import SwiftUI

/// What stands over the library's list (canvas L2-01, L2-02, L2-04, B-59, B-60, B-142, B-143): in landscape the section's
/// title in `display` with its count and the search at the end; under them one row of ovals: the order, the filters and,
/// at the end, «Подробно / Кратко» and «Выбрать» (B-58). While the search or a filter narrows the pieces, one line under
/// the row says how many are found of all and where (`PolkaLibraryFoundLine`); while pieces are chosen, their bar stands
/// there. In portrait the bar holds the title and the look, so the search takes the width (L2-02); narrower than 640 the
/// filters and the look wait behind «Отбор» (L2-04). «Недавние» has only the title and the search (B-12). A row wider
/// than its room is scrolled sideways (`row`).
struct PolkaLibraryTop: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let wide: Bool
    let narrow: Bool
    let title: String
    let count: Int?
    let text: UIText
    let ask: (PolkaLibraryAsking) -> Void
    @State private var filtersOpen = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if wide {
                HStack(spacing: PolkaSpace.md) {
                    PolkaLibraryTitle(title: title, count: count)
                    Spacer(minLength: PolkaSpace.md)
                    PolkaSearchField(search: $library.query.search, text: text)
                        .frame(maxWidth: PolkaLibraryMeasure.searchWidth)
                }
            } else {
                PolkaSearchField(search: $library.query.search, text: text)
            }
            if !browser.recentShown {
                row
                if browser.chosen != nil {
                    let chosen = browser.chosenPieces
                    PolkaLibraryChoosingBar(count: chosen.count, playlists: library.playlistsEditable, text: text,
                                            tag: { ask(.tagPieces(chosen)) }, playlist: { ask(.playlistPieces(chosen)) },
                                            delete: { ask(.delete(chosen)) }, done: { browser.choose(false) })
                } else if browser.tellsFound {
                    PolkaLibraryFoundLine(library: library, browser: browser, stacked: narrow || typeSize.isAccessibilitySize,
                                          text: text) { ask(.saveSelection) }
                }
            }
        }
        .polkaCatches()
    }

    /// The row of ovals, one line that is scrolled sideways where it has no room for the filters (design/polka/behavior.ru.md,
    /// part 3, «Чтение, скорость, библиотека», 9); «Выбрать» stays at its end (E-polka-library-8). At the accessibility
    /// sizes, and in a narrow window with no room for its three, every oval goes where it finds room.
    @ViewBuilder private var row: some View {
        if typeSize.isAccessibilitySize {
            loose
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) {
                    filters
                    Spacer(minLength: 0)
                    if wide { look }
                    chooseButton
                }
                if narrow { loose } else { scrolled }
            }
        }
    }

    private var loose: some View {
        PolkaFlow(spacing: PolkaSpace.sm) {
            filters
            if !narrow { look }
            chooseButton
        }
    }

    private var scrolled: some View {
        HStack(spacing: PolkaSpace.sm) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: PolkaSpace.sm) {
                    filters
                    if wide { look }
                }
            }
            .polkaScrollsInBar()
            chooseButton
        }
    }

    private var look: some View { PolkaLibraryLook(browser: browser, text: text).fixedSize() }

    @ViewBuilder private var filters: some View {
        PolkaLibraryOrder(sort: $library.query.sort, text: text)
        if narrow { filtersButton } else { PolkaLibraryFilters(library: library, text: text) }
    }

    /// «Отбор» (L2-04): the filters and the look in a popover, the button in the app's colours while a filter narrows the
    /// pieces.
    private var filtersButton: some View { // E-polka-library-5
        Button { filtersOpen = true } label: {
            Label { Text(text["polkaLibrary.filters"]) } icon: { PolkaIcon(.tools, size: PolkaMeasure.iconMedium) }
        }
        .buttonStyle(PolkaOvalStyle(on: browser.filtered))
        .polkaSelected(browser.filtered)
        .accessibilityValue(browser.filtered ? text["polkaLibrary.filters.on"] : "")
        .polkaPopover(isPresented: $filtersOpen) { PolkaLibraryFiltersPopover(library: library, browser: browser, text: text) }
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

/// «Подробно / Кратко» (kit rules: «Сегменты в шапке», kept on this iPad, `PolkaLibraryBrowser.look`), of every list but
/// «Недавние» (B-12).
struct PolkaLibraryLook: View {
    @ObservedObject var browser: PolkaLibraryBrowser
    let text: UIText

    var body: some View {
        PolkaSegments(name: text["polkaLibrary.look"], options: [
            PolkaOption(value: PolkaLibraryBrowser.Look.detailed, title: text["polkaLibrary.look.detailed"]),
            PolkaOption(value: PolkaLibraryBrowser.Look.brief, title: text["polkaLibrary.look.brief"]),
        ], selection: $browser.look, oval: true)
    }
}

/// What «Отбор» opens: the filters one under the other, then the look, no wider than the window.
struct PolkaLibraryFiltersPopover: View {
    let library: LibraryModel
    let browser: PolkaLibraryBrowser
    let text: UIText
    @Environment(\.polkaPopoverWidth) private var room
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaLibraryFilters(library: library, text: text, listed: true)
            PolkaLibraryLook(browser: browser, text: text)
        }
        .frame(width: room.map { typeSize.isAccessibilitySize ? $0 : min($0, PolkaSize.librarySidebar) }, alignment: .leading)
    }
}

/// The line under the filters while they or the search narrow the pieces (canvas B-59): how many are found and where, and
/// as words at its end «Сохранить подборку» (kept by name, it updates itself; not offered for a selection already saved)
/// and «Сбросить всё», the search and the filters cleared at once; `stacked`, the words stand under the line.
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
            word("polkaLibrary.selections.save", .plus, save)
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

/// The library's bar in portrait (P-05, L2-02): «Разделы», which opens the column of sections, the section's title and
/// count, `looks`, «Подробно / Кратко», which finds no room in the row of ovals here, and «Добавить пьесу» at the end,
/// over a `line` rule. A title with no room beside them, a playlist's on the mini, stands under them whole
/// (E-polka-library-11).
struct PolkaLibraryPortraitBar: View {
    let browser: PolkaLibraryBrowser
    let title: String
    let count: Int?
    let looks: Bool
    let text: UIText
    let sections: () -> Void
    let add: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(titled: true)
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                row(titled: false)
                PolkaLibraryTitle(title: title, count: count, lines: 2)
            }
        }
        .padding(.vertical, PolkaSpace.xs)
        .polkaCatches()
        .overlay(alignment: .bottom) { PolkaRule() }
    }

    private func row(titled: Bool) -> some View {
        HStack(spacing: PolkaSpace.md) {
            Button(action: sections) {
                Label { Text(text["polkaLibrary.sections"]) } icon: { PolkaIcon(.list, size: PolkaMeasure.iconMedium) }
            }
            .buttonStyle(PolkaOvalStyle())
            if titled { PolkaLibraryTitle(title: title, count: count) }
            Spacer(minLength: 0)
            if looks && !typeSize.isAccessibilitySize { PolkaLibraryLook(browser: browser, text: text).fixedSize() }
            PolkaLibraryAddButton(text: text, add: add)
        }
        .frame(minHeight: PolkaSize.topbar)
    }
}
