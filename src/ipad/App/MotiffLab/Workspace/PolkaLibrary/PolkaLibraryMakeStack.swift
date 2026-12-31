import SwiftUI

/// «Сделать стопкой» at a playlist (canvas B-100), beside «+ Добавить»: the playlist's pieces lie on an empty stack at once;
/// over a stack with pieces the musician chooses under it (`PolkaLibraryStackChoice`). A playlist that is the stack already says so.
struct PolkaLibraryMakeStack: View {
    @ObservedObject var stack: LibraryStack
    let to: PolkaLibraryToStack
    let playlist: ShelfPlaylist
    /// The choice stands under the button.
    @Binding var asks: Bool

    private var isChoice: Bool {
        if case .choice = stack.offer(playlist) { true } else { false }
    }

    var body: some View {
        let offer = stack.offer(playlist)
        PolkaLibraryMainButton(sign: .icon(.stopka), words: to.text["polkaStack.make"], spoken: to.text["polkaStack.make"]) {
            if isChoice { asks.toggle() } else { to.replace(with: playlist) }
        }
        .accessibilityValue(isChoice ? to.text[asks ? "polkaPiece.title.open" : "polkaPiece.title.closed"] : "")
        // Gone with the pieces taken off or put on in the rows below, the choice does not come back by itself.
        .onChange(of: isChoice) { _, now in if !now { asks = false } }
        .polkaUnavailable(telling: offer == .same ? PolkaAction(title: to.text["polkaStack.make.same"]) { to.tell(.ofStack(.words(to.text["polkaStack.make.same"]))) } : nil)
    }
}

/// What to do with the stack there is (canvas SP-04), said before the touch: «Заменить стопку», one saved nowhere becoming a playlist
/// first; «Объединить», only the pieces it lacks; «Не сейчас». Side by side, or one under another in a narrow window (`stacked`).
struct PolkaLibraryStackChoice: View {
    @ObservedObject var stack: LibraryStack
    let to: PolkaLibraryToStack
    let playlist: ShelfPlaylist
    let stacked: Bool
    let close: () -> Void

    var body: some View {
        if case .choice(let choice) = stack.offer(playlist) {
            let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: PolkaSpace.sm)) : AnyLayout(HStackLayout(spacing: PolkaSpace.sm))
            layout {
                card("polkaStack.replace", Self.replaced(choice, to.text)) { to.replace(with: playlist, keepingAs: choice.name) }
                card("polkaStack.join", Self.joined(choice, to.text)) { to.join(with: playlist) }
                    .polkaUnavailable(choice.adds == 0 ? Self.joined(choice, to.text) : nil)
                Button(to.text["polkaStack.notNow"], action: close).buttonStyle(.polka(.text)).fixedSize()
            }
            // The two are as high as the one with more words.
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .contain)
        }
    }

    /// «Нынешняя, 5 пьес, сохранится плейлистом «Стопка 30 декабря»».
    static func replaced(_ choice: StackChoice, _ text: UIText) -> String {
        text.format(choice.kept == nil ? "polkaStack.replace.keeps" : "polkaStack.replace.kept", text.count("polkaLibrary.pieces", choice.count), choice.kept ?? choice.name)
    }

    /// «Добавятся 2 пьесы, ещё 4 уже в стопке».
    static func joined(_ choice: StackChoice, _ text: UIText) -> String {
        guard choice.adds > 0 else { return text["polkaStack.join.none"] }
        let adds = text.count("polkaStack.join.adds", choice.adds)
        return choice.already == 0 ? adds : adds + text.format("polkaStack.join.already", String(choice.already))
    }

    private func card(_ title: String, _ detail: String, _ act: @escaping () -> Void) -> some View {
        Card(title: to.text[title], detail: detail) {
            close()
            act()
        }
    }

    private struct Card: View {
        let title: String
        let detail: String
        let act: () -> Void
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
            Button(action: act) {
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(title).polkaText(PolkaType.answerLead)
                    Text(detail).polkaText(PolkaType.cardKey).foregroundStyle(isEnabled ? PolkaColor.textMuted : PolkaColor.nodata)
                }
                .multilineTextAlignment(.leading)
                .padding(.horizontal, PolkaSpace.lg)
                .padding(.vertical, PolkaSpace.md)
                .frame(maxWidth: .infinity, minHeight: PolkaStackMeasure.choice, maxHeight: .infinity, alignment: .leading)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.lg))
            .background(PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(isEnabled ? PolkaColor.controlBorder : PolkaColor.hair, lineWidth: PolkaMeasure.controlBorderWidth) }
        }
    }
}
