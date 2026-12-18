import SwiftUI

/// The order and the filters over the pieces (brief 4.1.5, 4.1.6, 6.8.2 item 6; canvas B-58, B-59, B-60): «порядок» by
/// title, by composer or by the date opened; one composer, one tag, one playlist and «Только PDF без нот»; a filter set
/// has the kit's selected look (PolkaDropdown's `marked`); while they or the search narrow the pieces, at the end
/// «Сохранить подборку» (B-59: kept by name, it updates itself; not offered for a selection already saved, nor while
/// nothing is found, B-143) and «Сбросить всё», which clears the search and the filters at once. In a row over the pieces,
/// or one under the other in «Отбор» (L2-04).
struct PolkaLibraryFilters: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let text: UIText
    var axis = Axis.horizontal
    /// «Сбросить всё» at the end; the portrait row that scrolls puts it outside itself (`PolkaLibraryClearAll`).
    var clearsAll = true
    let saveSelection: () -> Void

    var body: some View {
        let stack = axis == .horizontal ? AnyLayout(HStackLayout(spacing: PolkaSpace.sm))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: PolkaSpace.sm))
        stack {
            dropdown("polkaLibrary.composer", library.composers, $library.query.composer)
            dropdown("polkaLibrary.tag", library.tags, $library.query.tag)
            if !library.playlists.isEmpty {
                dropdown("polkaLibrary.playlist", library.playlists, $library.query.playlist)
            }
            if library.entries.contains(where: \.withoutNotes) {
                PolkaLibraryCheckbox(title: text["polkaLibrary.withoutNotes"], isOn: $library.query.withoutNotes)
            }
            if library.query.narrows {
                Spacer(minLength: 0)
                if browser.shownSelection == nil, browser.list.found > 0 {
                    Button(action: saveSelection) {
                        Label { Text(text["polkaLibrary.selections.save"]) } icon: { PolkaIcon(.plus, size: PolkaMeasure.iconMedium) }
                    }
                    .buttonStyle(.polka(.normal))
                    .accessibilityHint(text["polkaLibrary.selections.save.line"])
                }
                if clearsAll { PolkaLibraryClearAll(browser: browser, text: text) }
            }
        }
    }

    /// One filter's list: «Все» and the library's values, each once whatever its letter case.
    private func dropdown(_ caption: String, _ values: [String], _ selection: Binding<String?>) -> some View {
        let options = [PolkaOption<String?>(value: nil, title: text["polkaLibrary.any"])]
            + values.map { PolkaOption<String?>(value: $0, title: $0) }
        return PolkaDropdown(caption: text[caption], options: options, selection: selection, marked: selection.wrappedValue != nil)
            .frame(maxWidth: PolkaMeasure.libraryTagsColumn)
    }
}

/// «Сбросить всё»: the search and the filters cleared at once.
struct PolkaLibraryClearAll: View {
    let browser: PolkaLibraryBrowser
    let text: UIText

    var body: some View {
        Button {
            browser.clearAll()
        } label: {
            Label { Text(text["polkaLibrary.clearAll"]) } icon: { PolkaIcon(.x, size: PolkaMeasure.iconSmall) }
        }
        .buttonStyle(.polka(.text))
    }
}

/// The order of the pieces: by title (the letters and the index), by composer (groups) or by the date opened (today,
/// this week, earlier).
struct PolkaLibraryOrder: View {
    @Binding var sort: LibrarySort
    let text: UIText

    var body: some View {
        PolkaDropdown(caption: text["polkaLibrary.order"], options: [
            PolkaOption(value: LibrarySort.title, title: text["polkaLibrary.order.title"]),
            PolkaOption(value: LibrarySort.composer, title: text["polkaLibrary.order.composer"]),
            PolkaOption(value: LibrarySort.recent, title: text["polkaLibrary.order.recent"]),
        ], selection: $sort, fitsAll: true)
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// A tick box with its words (canvas B-58 «Только PDF без нот», B-61's playlists): a `control-border` square, `ink` with
/// a tick when on, read as selected. The kit names no tick box among its components (a question for Andrei, track note
/// claude-v20-s1-library); it is drawn of the choice row's values.
struct PolkaLibraryCheckbox: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: PolkaSpace.md) {
                PolkaLibraryTick(on: isOn)
                Text(title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                    .multilineTextAlignment(.leading)
            }
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.md))
        .polkaSelected(isOn)
    }
}

/// The tick box's square.
struct PolkaLibraryTick: View {
    let on: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xs)
        ZStack {
            shape.fill(on ? PolkaColor.ink : PolkaColor.paper)
            shape.strokeBorder(on ? PolkaColor.ink : PolkaColor.controlBorder, lineWidth: PolkaMeasure.selectedBorder)
            if on { PolkaIcon(.check, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.paper) }
        }
        .frame(width: PolkaMeasure.iconLarge, height: PolkaMeasure.iconLarge)
        .accessibilityHidden(true)
    }
}
