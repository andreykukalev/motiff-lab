import SwiftUI

/// The library's column of sections (kit rules, «Области»: 304 wide; canvas B-12, B-58, B-99): «Библиотека» with «Добавить
/// пьесу», then «Недавние» and «Все пьесы», the playlists and the tags, each with its count. The section shown is marked
/// as the canvas draws it, a dark row (`ledge`, `on-ledge`), and read as selected. In portrait the same column opens from
/// «Разделы» (P-05). What the canvas also shows and stage 1 does not have yet (saved selections, «Все теги», «Справка»,
/// «Играть поверх», «Настройки») is left out: the track note's questions.
struct PolkaLibrarySections: View {
    @ObservedObject var library: LibraryModel
    @ObservedObject var browser: PolkaLibraryBrowser
    let text: UIText
    /// The header with its title and «Добавить пьесу» (landscape); in portrait the screen's bar holds them.
    var header = true
    let add: () -> Void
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
                    chosen: !browser.recentShown && browser.onlyTag == nil && browser.onlyPlaylist == nil) { browser.showAll() }
                overline(text["polkaLibrary.playlists"])
                if library.shelfPlaylists.isEmpty {
                    Text(text["polkaLibrary.playlists.none"])
                        .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                        .padding(.horizontal, PolkaSpace.sm)
                }
                ForEach(library.shelfPlaylists, id: \.id) { playlist in
                    row(.list, playlist.name, count: LibraryGroup.of(playlist, library.entries).count,
                        chosen: browser.onlyPlaylist == playlist.name) { browser.showPlaylist(playlist.name) }
                }
                if !library.tags.isEmpty {
                    overline(text["polkaLibrary.tags"])
                    ForEach(library.tags, id: \.self) { tag in
                        row(.tag, tag, count: PolkaLibraryList.tagged(tag, in: library.entries),
                            chosen: browser.onlyTag == tag) { browser.showTag(tag) }
                    }
                }
            }
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
        }
        .background(PolkaColor.surface2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaLibrary.sections"])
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

    private func row(_ icon: PolkaIconName, _ title: String, count: Int, chosen: Bool, _ show: @escaping () -> Void) -> some View {
        Button {
            show()
            self.chosen()
        } label: {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(icon)
                Text(title).polkaText(PolkaType.labelSm).lineLimit(1)
                Spacer(minLength: PolkaSpace.sm)
                Text(String(count)).polkaText(PolkaType.small).monospacedDigit()
                    .foregroundStyle(chosen ? PolkaColor.onLedgeMuted : PolkaColor.textMuted)
            }
            .foregroundStyle(chosen ? PolkaColor.onLedge : PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin)
            .background(chosen ? PolkaColor.ledge : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.md))
        .polkaSelected(chosen)
        .accessibilityLabel(text.format("polkaLibrary.section.spoken", title, String(count)))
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

/// «Добавить пьесу»: the plus on `ledge`, 44 square, corners `radius.md`.
struct PolkaLibraryAddButton: View {
    let text: UIText
    let add: () -> Void

    var body: some View {
        Button(action: add) {
            PolkaIcon(.plus, size: PolkaMeasure.iconLarge)
                .foregroundStyle(PolkaColor.onLedge)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                .background(PolkaColor.ledge, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        }
        .buttonStyle(PolkaPressStyle(surface: .shelf, cornerRadius: PolkaRadius.md))
        .accessibilityLabel(text["polkaLibrary.add"])
    }
}
