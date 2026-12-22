import SwiftUI

/// «Все теги» (brief 6.8.2 item 4: the tags renamed, merged and deleted in one place; canvas B-58's «Все теги · 14:
/// переименовать, слить», the dialog itself not drawn: built from the kit's parts): every tag of the library with how many
/// pieces have it; «Переименовать» turns its row into a field, and a name another tag has merges the two; «Удалить тег»
/// takes it off every piece, after the screen asks (it cannot be undone).
struct PolkaLibraryTagsDialog: View {
    @ObservedObject var library: LibraryModel
    let text: UIText
    let remove: (String) -> Void
    let done: (Bool) -> Void
    let close: () -> Void
    @State private var renaming: String?
    @State private var name = ""
    @State private var saving = false
    @FocusState private var focused: Bool

    var body: some View {
        PolkaDialog(title: text["polkaLibrary.tags.all"], width: PolkaMeasure.dialogNarrowWidth, close: close) {
            PolkaCloseButton(title: text["polkaLibrary.close"], close: close)
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                Text(text["polkaLibrary.tags.merge"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, PolkaSpace.sm)
                ForEach(library.tags, id: \.self) { tag in
                    row(tag).overlay(alignment: .bottom) { PolkaRule() }
                }
            }
        } footer: {
            EmptyView()
        }
    }

    @ViewBuilder private func row(_ tag: String) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.tag, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink)
            if renaming == tag {
                TextField(tag, text: $name)
                    .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit { rename(tag) }
                    .accessibilityLabel(text.format("polkaLibrary.tags.rename.spoken", tag))
                Button(text["polkaLibrary.tags.rename"]) { rename(tag) }
                    .buttonStyle(.polka(.text))
                    .disabled(saving || LibraryShelf.clean(name) == nil)
            } else {
                Text(tag).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).lineLimit(1)
                Text(text.count("polkaLibrary.pieces", PolkaLibraryList.tagged(tag, in: library.entries)))
                    .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                Spacer(minLength: PolkaSpace.sm)
                Button(text["polkaLibrary.tags.rename"]) {
                    name = tag
                    renaming = tag
                    focused = true
                }
                .buttonStyle(.polka(.text))
                .accessibilityLabel(text.format("polkaLibrary.tags.rename.spoken", tag))
                Button {
                    remove(tag)
                } label: {
                    PolkaIcon(.trash, size: PolkaMeasure.iconMedium).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.md))
                .foregroundStyle(PolkaColor.danger)
                .accessibilityLabel(text.format("polkaLibrary.tags.remove.spoken", tag))
                .help(text.format("polkaLibrary.tags.remove.spoken", tag))
            }
        }
        .frame(minHeight: PolkaSize.touchMin)
    }

    /// The tag renamed on every piece that has it (merged with the tag named so, if there is one).
    private func rename(_ tag: String) {
        guard let clean = LibraryShelf.clean(name), !saving else { return }
        guard clean != tag else { return renaming = nil }
        saving = true
        Task {
            let all = await PolkaLibraryTagEdit.rename(tag, to: clean)
                .write(to: PolkaLibraryTagEdit.pieces(with: tag, in: library.entries), in: library)
            saving = false
            renaming = nil
            done(all)
        }
    }
}
