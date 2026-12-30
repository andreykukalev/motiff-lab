import SwiftUI

/// The filters over the pieces (brief 4.1.6, 6.8.2 item 6; canvas L2-01, L2-07, L2-08, B-59, B-60): one composer, what the
/// pieces hold (`PolkaLibraryMaterialPlate`) and one tag, each a plate in the app's colours while it narrows the pieces. A
/// playlist is chosen in the column of sections, which the canvas's row leaves out: it stands in the row only while it
/// narrows the pieces. `listed`, one under the other in «Отбор» (L2-04): the playlists always.
struct PolkaLibraryFilters: View {
    @ObservedObject var library: LibraryModel
    let checks: PdfChecks
    let text: UIText
    var listed = false

    var body: some View {
        plate("polkaLibrary.composer.caption", library.composers, $library.query.composer)
        if library.query.material != nil || library.entries.contains(where: { $0.pdf != nil }) {
            PolkaLibraryMaterialPlate(entries: library.entries, checks: checks, chosen: $library.query.material, text: text)
        }
        plate("polkaLibrary.tag.caption", library.tags, $library.query.tag)
        if library.query.playlist != nil || (listed && !library.playlists.isEmpty) {
            plate("polkaLibrary.playlist.caption", library.playlists, $library.query.playlist)
        }
    }

    private func plate(_ caption: String, _ values: [String], _ selection: Binding<String?>) -> some View {
        PolkaOvalMenu(caption: text[caption], value: selection.wrappedValue ?? text["polkaLibrary.any.value"],
                      on: selection.wrappedValue != nil) {
            choices(caption, values, selection)
        }
    }

    /// One filter's list: «Все» and the library's values, each once whatever its letter case.
    private func choices(_ caption: String, _ values: [String], _ selection: Binding<String?>) -> some View {
        Picker(text[caption], selection: selection) {
            Text(text["polkaLibrary.any"]).tag(String?.none)
            ForEach(values, id: \.self) { Text($0).tag(String?.some($0)) }
        }
    }
}

/// The order of the pieces (brief 4.1.5): by title (the letters and the index), by composer (groups) or by the date opened
/// (today, this week, earlier).
struct PolkaLibraryOrder: View {
    @Binding var sort: LibrarySort
    let text: UIText

    private static let offered: [LibrarySort] = [.title, .composer, .recent]

    var body: some View {
        PolkaOvalMenu(caption: text["polkaLibrary.order"], value: text["polkaLibrary.order." + sort.rawValue], icon: .sort) {
            Picker(text["polkaLibrary.order"], selection: $sort) {
                ForEach(Self.offered, id: \.self) { Text(text["polkaLibrary.order." + $0.rawValue]).tag($0) }
            }
        }
    }
}

/// A tick box with its words (canvas B-61's playlists): a `control-border` square, `ink` with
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
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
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
