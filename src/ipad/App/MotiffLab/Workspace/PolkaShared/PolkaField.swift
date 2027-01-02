import SwiftUI

/// The search field of the library, of the list under a piece's title and of the intake's list of pieces (brief 4.1.4, 6.8.2 item 2; canvas B-12, B-59, B-143, P-05): the kit's field (`polkaField`),
/// which opens empty, or as high as the `height` over the library's list, its magnifier, the words typed as the list narrows with each key, and «Очистить поиск»
/// while something is typed. Focused, its frame is `ink`, as B-59 draws it.
struct PolkaSearchField: View {
    @Binding var search: String
    let text: UIText
    /// The words of the empty field.
    var prompt = "polkaLibrary.search"
    var height: CGFloat?
    /// The keyboard's «Искать» or Enter.
    var submit: () -> Void = {}
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.search, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted)
            TextField(text[prompt], text: $search, prompt: Text(text[prompt]).foregroundStyle(PolkaColor.textMuted))
                .polkaText(PolkaType.body)
                .foregroundStyle(PolkaColor.ink)
                .focused($focused)
                .submitLabel(.search)
                .onSubmit(submit)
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
        .polkaField(focused: focused, opensEmpty: true, height: height ?? PolkaSize.field)
        .onTapGesture { focused = true }
    }
}
