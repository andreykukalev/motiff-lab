import SwiftUI

/// A dialog of «Полка», on every screen (kit rules, «Области»: in the middle, corners `radius.2xl`, `scrim` under it, the `dialog`
/// shadow; canvas B-26, B-61, B-70, B-139): a `paper` card with its title in `title-panel` and its close or its text button at the
/// header's end over a `line` rule, its content inside the kit's 20, and its footer, on `PolkaDialogCard`.
struct PolkaDialog<Trailing: View, Content: View, Footer: View>: View {
    let title: String
    let width: CGFloat
    let close: () -> Void
    @ViewBuilder let trailing: Trailing
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    /// The content's own height as last laid out; nil before that.
    @State private var insideHeight: CGFloat?

    var body: some View {
        PolkaDialogCard(width: width, close: close) {
            VStack(spacing: 0) {
                HStack(spacing: PolkaSpace.md) {
                    Text(title).polkaText(PolkaType.titlePanel).foregroundStyle(PolkaColor.ink).lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    trailing
                }
                .padding(.leading, PolkaSpace.xl)
                .padding(.trailing, PolkaSpace.sm)
                .frame(minHeight: PolkaSize.panelHeader)
                .polkaCatches()
                .overlay(alignment: .bottom) { PolkaRule() }
                // As high as its content, scrolling only when the room is lower than that: the screen, or what the
                // keyboard leaves of it. The same view either way, so a field typed in keeps the keyboard as the
                // keyboard takes the room (two views to choose from made the field anew, and it lost the keyboard).
                ScrollView {
                    inside.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { insideHeight = $0 }
                }
                .frame(maxHeight: insideHeight)
                .scrollBounceBehavior(.basedOnSize)
                footer
            }
        }
    }

    private var inside: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PolkaSpace.xl)
    }
}

/// The card a dialog and the settings' sheet (B-97) stand on: `paper` with corners `radius.2xl` and the `dialog` shadow, in
/// the middle over the `scrim`. In portrait it narrows to the screen's width with the kit's margins (plan, «Книжная
/// ориентация»). A touch on the scrim closes it, as the canvas's dimmed library under it suggests; VoiceOver reads it as
/// modal and its escape closes it.
struct PolkaDialogCard<Content: View>: View {
    let width: CGFloat
    let close: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xxl)
        ZStack {
            PolkaColor.scrim
                .ignoresSafeArea()
                .onTapGesture(perform: close)
                .accessibilityHidden(true)
            content
                .frame(maxWidth: width)
                .background(PolkaColor.paper, in: shape)
                .clipShape(shape)
                .polkaShadow(PolkaShadow.dialog)
                .padding(PolkaSpace.xl)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape, close)
        }
    }
}

/// «Сохранено» where a dialog's saving button was: that button leaves the dialog open, and is back once something is changed.
struct PolkaDialogSaved: View {
    let text: UIText

    var body: some View {
        Text(text["polkaLibrary.saved"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.touchMin)
            .onAppear { UIAccessibility.post(notification: .announcement, argument: text["polkaLibrary.saved"]) }
    }
}

/// A dialog's buttons at its foot, at the end, over a `line` rule.
struct PolkaDialogButtons<Buttons: View>: View {
    @ViewBuilder let buttons: Buttons

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            Spacer(minLength: 0)
            buttons
        }
        .padding(PolkaSpace.xl)
        .polkaCatches()
        .overlay(alignment: .top) { PolkaRule() }
    }
}

/// A name asked for (a new playlist, a selection saved, a recording's segment or mark): one field, then «Отмена» and
/// the action, which acts only on a name (the kit: an action that would do nothing is not offered, so it waits for
/// one), unless the name `mayBeEmpty` (a segment is saved with none, and an emptied name is taken off): then `save`
/// gets "" for none. `initial` is the name the field opens with, once: what is typed stays when the dialog is drawn or
/// shown again.
struct PolkaNameDialog: View {
    let title: String
    let placeholder: String
    let action: String
    let text: UIText
    let line: String?
    let mayBeEmpty: Bool
    let save: (String) -> Void
    let close: () -> Void
    @State private var name: String
    @FocusState private var focused: Bool

    init(title: String, placeholder: String, action: String, text: UIText, line: String? = nil, initial: String = "",
         mayBeEmpty: Bool = false, save: @escaping (String) -> Void, close: @escaping () -> Void) {
        self.title = title
        self.placeholder = placeholder
        self.action = action
        self.text = text
        self.line = line
        self.mayBeEmpty = mayBeEmpty
        self.save = save
        self.close = close
        _name = State(initialValue: initial)
    }

    var body: some View {
        PolkaDialog(title: title, width: PolkaMeasure.dialogNarrowWidth, close: close) {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                if let line {
                    Text(line).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                TextField(placeholder, text: $name)
                    .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(done)
                    .accessibilityLabel(placeholder)
                    .padding(.horizontal, PolkaSpace.md)
                    .polkaField(focused: focused)
            }
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(action, action: done).buttonStyle(.polka(.main))
                    .disabled(!mayBeEmpty && LibraryShelf.clean(name) == nil)
            }
        }
        .onAppear { focused = true }
    }

    private func done() {
        let clean = LibraryShelf.clean(name)
        guard mayBeEmpty || clean != nil else { return }
        close()
        save(clean ?? "")
    }
}
