import SwiftUI

/// The search field of the library and of the intake's list of pieces (brief 4.1.4, 6.8.2 item 2; canvas B-12, B-59, B-143, P-05): on `paper` in a
/// `control-border` frame of 44 or the `height` over the library's list, its magnifier, the words typed as the list narrows with each key, and «Очистить поиск»
/// while something is typed. Focused, its frame is `ink`, as B-59 draws it.
struct PolkaSearchField: View {
    @Binding var search: String
    let text: UIText
    /// The words of the empty field.
    var prompt = "polkaLibrary.search"
    var height = PolkaSize.touchMin
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.search, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted)
            TextField(text[prompt], text: $search)
                .polkaText(PolkaType.body)
                .foregroundStyle(PolkaColor.ink)
                .focused($focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .polkaListTouch(nil)
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    PolkaIcon(.x, size: PolkaMeasure.iconSmall)
                        .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
                .accessibilityLabel(text["polkaLibrary.search.clear"])
                .help(text["polkaLibrary.search.clear"])
            }
        }
        .padding(.leading, PolkaSpace.md)
        .polkaField(focused: focused, height: height)
        .onTapGesture { focused = true }
    }
}

extension View {
    /// A field of «Полка» (the search, B-61's title, composer and tags, a name, «Свой темп»): on `paper` in a `control-border` frame,
    /// at least 44 high or the `height` its board gives, its frame `ink` while it is typed in, as B-59 and B-61 draw it, and `danger` when what it holds was
    /// refused (AC-08), as thick as `line`.
    func polkaField(focused: Bool, refused: Bool = false, height: CGFloat = PolkaSize.touchMin, radius: CGFloat = PolkaRadius.md,
                    frame line: CGFloat = PolkaMeasure.controlBorderWidth) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        return frame(minHeight: height)
            .background(PolkaColor.paper, in: shape)
            .overlay {
                shape.strokeBorder(refused ? PolkaColor.danger : focused ? PolkaColor.ink : PolkaColor.controlBorder,
                                   lineWidth: line)
            }
            .contentShape(shape)
            .polkaListTouch(nil)
    }
}
