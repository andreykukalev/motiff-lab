import SwiftUI

/// «⋯» beside a row (kit rules, «Библиотека: плотный список»): 44×44, named «„Название“: сведения, плейлист, тег, удалить» (`name`); its
/// rows close it and open what they name, as «Ещё» does on the piece screen (B-102).
struct PolkaLibraryMoreButton: View {
    let title: String
    let actions: [PolkaAction]
    let text: UIText

    /// Its VoiceOver name, which says «плейлист» only where its menu offers «Добавить в плейлист» (the playlists can
    /// change, `PolkaLibraryScreen.more`).
    static func name(_ title: String, actions: [PolkaAction], text: UIText) -> String {
        let playlist = actions.contains { $0.title == text["polkaLibrary.choose.playlist"] }
        return text.format(playlist ? "polkaLibrary.card.more" : "polkaLibrary.card.moreNoPlaylist", title)
    }

    var body: some View {
        PolkaMoreButton(name: Self.name(title, actions: actions, text: text)) { close in
            PolkaLibraryMoreItems(actions: actions, close: close)
        }
    }
}

/// What a «⋯» of the library holds, a row's or an observation's: its actions, one under the other.
struct PolkaLibraryMoreItems: View {
    let actions: [PolkaAction]
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(actions.enumerated()), id: \.offset) { at, action in
                if at > 0 { PolkaRule() }
                PolkaMoreItem(title: action.title, close: close, action: action.perform)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}
