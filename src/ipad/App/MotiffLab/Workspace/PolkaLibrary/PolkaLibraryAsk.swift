import SwiftUI

/// A confirmation of the library (kit rules, «Опасное действие»: asked only when it cannot be undone): what goes, in
/// words, then «Отмена» and the action in `danger`. The library's dialog, narrow.
struct PolkaLibraryConfirm: View {
    let title: String
    let line: String
    let action: String
    let text: UIText
    let confirm: () -> Void
    let close: () -> Void

    var body: some View {
        PolkaLibraryDialog(title: title, width: PolkaMeasure.dialogNarrowWidth, close: close) {
            EmptyView()
        } content: {
            Text(line).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
        } footer: {
            PolkaLibraryDialogButtons {
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(action) {
                    close()
                    confirm()
                }
                .buttonStyle(.polka(.danger))
            }
        }
        .onAppear { UIAccessibility.post(notification: .announcement, argument: line) }
    }
}

/// A name asked for (a new playlist, a selection saved, a recording's segment or mark): one field, then «Отмена» and
/// the action, which acts only on a name (the kit: an action that would do nothing is not offered, so it waits for
/// one), unless the name `mayBeEmpty` (a segment is saved with none, and an emptied name is taken off): then `save`
/// gets "" for none. `initial` is the name the field opens with, once: what is typed stays when the dialog is drawn or
/// shown again.
struct PolkaLibraryNameDialog: View {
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
        PolkaLibraryDialog(title: title, width: PolkaMeasure.dialogNarrowWidth, close: close) {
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
                    .polkaLibraryField(focused: focused)
            }
        } footer: {
            PolkaLibraryDialogButtons {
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

/// A dialog's buttons at its foot, at the end, over a `line` rule.
struct PolkaLibraryDialogButtons<Buttons: View>: View {
    @ViewBuilder let buttons: Buttons

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            Spacer(minLength: 0)
            buttons
        }
        .padding(PolkaSpace.xl)
        .overlay(alignment: .top) { PolkaRule() }
    }
}
