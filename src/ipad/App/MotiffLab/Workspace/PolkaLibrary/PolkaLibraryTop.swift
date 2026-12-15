import SwiftUI

/// What stands over the library's list (canvas B-12, B-58, B-59, B-60, P-05): in landscape the section's title in
/// `display` with its count, the search at the end and, over the pieces, the order; under them the filters and, while
/// they or the search narrow the pieces, how many are found of all («5 из 214.»). In portrait the bar holds the title, so
/// the search takes the width and the order and the filters scroll sideways under it.
struct PolkaLibraryTop: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let wide: Bool
    let title: String
    let count: Int
    let text: UIText

    private var pieces: Bool { !browser.recentShown }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if wide {
                HStack(spacing: PolkaSpace.md) {
                    PolkaLibraryTitle(title: title, count: count)
                    Spacer(minLength: PolkaSpace.md)
                    PolkaLibrarySearchField(search: $library.query.search, text: text)
                        .frame(maxWidth: PolkaMeasure.librarySearchWidth)
                    if pieces { PolkaLibraryOrder(sort: $library.query.sort, text: text) }
                }
                if pieces { PolkaLibraryFilters(library: library, browser: browser, text: text) }
            } else {
                PolkaLibrarySearchField(search: $library.query.search, text: text)
                if pieces {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: PolkaSpace.sm) {
                            PolkaLibraryOrder(sort: $library.query.sort, text: text)
                            PolkaLibraryFilters(library: library, browser: browser, text: text)
                        }
                    }
                }
            }
            if pieces && library.query.narrows && browser.list.found > 0 {
                Text(text.format("polkaLibrary.found", String(browser.list.found), String(browser.list.total)))
                    .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
            }
        }
    }
}

/// The section's title in `display` and its count beside it.
struct PolkaLibraryTitle: View {
    let title: String
    let count: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            Text(title).polkaText(PolkaType.display).foregroundStyle(PolkaColor.ink).lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Text(String(count)).polkaText(PolkaType.label).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// The library's bar in portrait (P-05): «Разделы», which opens the column of sections, the section's title and count,
/// and «Добавить пьесу» at the end, over a `line` rule.
struct PolkaLibraryPortraitBar: View {
    let title: String
    let count: Int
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
