import SwiftUI

/// The search field of the library (brief 4.1.4, 6.8.2 item 2; canvas B-12, B-59, B-143, P-05): on `paper` in a
/// `control-border` frame of 44, its magnifier, the words typed as the list narrows with each key, and «Очистить поиск»
/// while something is typed. Focused, its frame is `ink`, as B-59 draws it.
struct PolkaLibrarySearchField: View {
    @Binding var search: String
    let text: UIText
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            // A touch on the magnifier or beside the words types in the field. The touch is taken beside «Очистить
            // поиск», never over it: over the whole field it left the button out of the accessibility hit test, which
            // answered with the field where the button stands (the walk in portrait, run 49988486251).
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.search, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted)
                TextField(text["polkaLibrary.search"], text: $search)
                    .polkaText(PolkaType.body)
                    .foregroundStyle(PolkaColor.ink)
                    .focused($focused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            .padding(.leading, PolkaSpace.md)
            .frame(minHeight: PolkaSize.touchMin)
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    PolkaIcon(.x, size: PolkaMeasure.iconSmall)
                        .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.sm))
                .accessibilityLabel(text["polkaLibrary.search.clear"])
            }
        }
        .polkaLibraryField(focused: focused)
    }
}

extension View {
    /// A field of the library (the search, B-61's title, composer and tags): on `paper` in a `control-border` frame,
    /// at least 44 high, its frame `ink` while it is typed in, as B-59 and B-61 draw it.
    func polkaLibraryField(focused: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return frame(minHeight: PolkaSize.touchMin)
            .background(PolkaColor.paper, in: shape)
            .overlay {
                shape.strokeBorder(focused ? PolkaColor.ink : PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth)
            }
            .contentShape(shape)
    }
}

/// The order and the filters over the pieces (brief 4.1.5, 4.1.6, 6.8.2 item 6; canvas B-58, B-59, B-60): «порядок» by
/// title, by composer or by the date opened; one composer, one tag, one playlist and «Только PDF без нот»; a filter set
/// has the kit's selected look (PolkaDropdown's `marked`); while they or the search narrow the pieces, at the end
/// «Сохранить подборку» (B-59: kept by name, it updates itself; not offered for a selection already saved, nor while
/// nothing is found, B-143) and «Сбросить всё», which clears the search and the filters at once.
struct PolkaLibraryFilters: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let text: UIText
    let saveSelection: () -> Void

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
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
                Button {
                    browser.clearAll()
                } label: {
                    Label { Text(text["polkaLibrary.clearAll"]) } icon: { PolkaIcon(.x, size: PolkaMeasure.iconSmall) }
                }
                .buttonStyle(.polka(.text))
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
