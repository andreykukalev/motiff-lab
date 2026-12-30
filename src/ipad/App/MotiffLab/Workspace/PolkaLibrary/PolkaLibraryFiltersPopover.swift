import SwiftUI

/// What «Отбор» of a narrow window opens (canvas L2-04, L2-10): a composer, a tag and, where there are some, a playlist,
/// each a row that opens its list; the materials; at the foot «Сбросить», which takes the filters off and keeps the
/// search, and «Показать 61», which closes it over what is found. A filter works as it is chosen, so a touch outside
/// loses nothing (E-polka-library-5).
struct PolkaLibraryFiltersPopover: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let text: UIText
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                row("polkaLibrary.composer.caption", library.composers, $library.query.composer)
                row("polkaLibrary.tag.caption", library.tags, $library.query.tag)
                if !library.playlists.isEmpty { row("polkaLibrary.playlist.caption", library.playlists, $library.query.playlist) }
                PolkaRule().padding(.vertical, PolkaSpace.xs)
                Text(text["polkaLibrary.materials.caption"]).polkaText(PolkaType.shelfLabel).foregroundStyle(PolkaColor.textMuted)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.vertical, PolkaSpace.xs)
            }
            .padding(.horizontal, PolkaSpace.sm)
            PolkaLibraryMaterialList(entries: library.entries, checks: browser.checks, chosen: library.query.material, text: text) {
                library.query.material = $0
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) { buttons }
                VStack(spacing: PolkaSpace.sm) { buttons }
            }
            .padding(.top, PolkaSpace.sm)
        }
        .modifier(PolkaLibraryPopoverWidth(width: PolkaLibraryMeasure.filtersList))
    }

    private func row(_ caption: String, _ values: [String], _ selection: Binding<String?>) -> some View {
        PolkaMenuRow(name: text[caption],
                     options: ([nil] + values.map(Optional.some)).map { PolkaOption<String?>(value: $0, title: $0 ?? text["polkaLibrary.any"]) },
                     selection: selection)
    }

    @ViewBuilder private var buttons: some View {
        Button(text["polkaLibrary.clearAll"], action: browser.clearFilters)
            .buttonStyle(.polka(.normal, place: .panel))
            .disabled(!browser.filtered)
        Button(action: close) {
            Text(text.format("polkaLibrary.filters.show", String(browser.list.found))).frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(.main, place: .panel))
    }
}

/// A list of the library's filters in a popover: as wide as the canvas draws it, no wider than the window, and as wide as
/// that at the accessibility sizes.
struct PolkaLibraryPopoverWidth: ViewModifier {
    let width: CGFloat
    @Environment(\.polkaPopoverWidth) private var room
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        content.frame(width: room.map { typeSize.isAccessibilitySize ? $0 : min($0, width) }, alignment: .leading)
    }
}
