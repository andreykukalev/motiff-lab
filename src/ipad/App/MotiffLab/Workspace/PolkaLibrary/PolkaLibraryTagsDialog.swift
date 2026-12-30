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

    var body: some View {
        PolkaLibraryNamesDialog(
            title: text["polkaLibrary.tags.all"], line: text["polkaLibrary.tags.merge"], icon: .tag,
            items: library.tags.map { .init(name: $0, count: text.count("polkaLibrary.pieces", PolkaLibraryList.tagged($0, in: library.entries))) },
            text: text, renameSpoken: { text.format("polkaLibrary.tags.rename.spoken", $0) },
            removeSpoken: { text.format("polkaLibrary.tags.remove.spoken", $0) }, clean: { LibraryShelf.clean($0) },
            rename: { tag, name in
                // The tag renamed on every piece that has it (merged with the tag named so, if there is one).
                done(await PolkaLibraryTagEdit.rename(tag, to: name).write(to: PolkaLibraryTagEdit.pieces(with: tag, in: library.entries), in: library))
            }, remove: remove, close: close)
    }
}

/// The library's names of one kind, renamed and deleted in one place (the tags, «Все теги»; the labels of приёмы,
/// «Переименовать, удалить» of canvas T-03): each with what it is on; «Переименовать» turns its row into a field, and
/// the trash asks the screen to delete it. `hand` writes the names as the musician's hand does (a label's).
struct PolkaLibraryNamesDialog: View {
    struct Item: Identifiable {
        let name: String
        /// What it is on, in words: «7 пьес», «5 мест».
        let count: String
        var id: String { name }
    }

    let title: String
    let line: String
    let icon: PolkaIconName
    let items: [Item]
    var hand = false
    let text: UIText
    /// VoiceOver's names of a row's «Переименовать» and of its trash.
    let renameSpoken: (String) -> String
    let removeSpoken: (String) -> String
    /// What is typed as the name it is saved under; nil for none.
    let clean: (String) -> String?
    /// The name saved for the one renamed; the row waits for it.
    let rename: (_ old: String, _ new: String) async -> Void
    let remove: (String) -> Void
    let close: () -> Void
    @State private var renaming: String?
    @State private var name = ""
    @State private var saving = false
    @FocusState private var focused: Bool

    var body: some View {
        PolkaDialog(title: title, width: PolkaMeasure.dialogNarrowWidth, close: close) {
            PolkaCloseButton(title: text["polkaLibrary.close"], close: close)
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                Text(line).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        if item.id != items.first?.id { PolkaRule() }
                        row(item)
                    }
                }
                .polkaRaised()
            }
        } footer: {
            EmptyView()
        }
    }

    @ViewBuilder private func row(_ item: Item) -> some View {
        let tag = item.name
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(icon, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink)
            if renaming == tag {
                TextField(tag, text: $name)
                    .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit { save(tag) }
                    .accessibilityLabel(renameSpoken(tag))
                Button(text["polkaLibrary.tags.rename"]) { save(tag) }
                    .buttonStyle(.polka(.text))
                    .disabled(saving || clean(name) == nil)
            } else {
                Text(tag).polkaText(hand ? PolkaType.handMark.sized(PolkaMeasure.labelChipText) : PolkaType.label)
                    .foregroundStyle(PolkaColor.ink)
                Text(item.count)
                    .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                Spacer(minLength: PolkaSpace.sm)
                Button(text["polkaLibrary.tags.rename"]) {
                    name = tag
                    renaming = tag
                    focused = true
                }
                .buttonStyle(.polka(.text))
                .accessibilityLabel(renameSpoken(tag))
                Button {
                    remove(tag)
                } label: {
                    PolkaIcon(.trash, size: PolkaMeasure.iconMedium).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
                .foregroundStyle(PolkaColor.danger)
                .accessibilityLabel(removeSpoken(tag))
                .help(removeSpoken(tag))
            }
        }
        .padding(.leading, PolkaSpace.md)
        .padding(.vertical, PolkaSpace.xs)
        .frame(minHeight: PolkaSize.control)
        // The row whose name is typed is the field itself: no frame stands inside the white, its `ink` line goes round the row.
        .overlay {
            if renaming == tag {
                RoundedRectangle(cornerRadius: PolkaRadius.md).strokeBorder(PolkaColor.ink, lineWidth: PolkaMeasure.selectedBorder)
                    .allowsHitTesting(false)
            }
        }
    }

    /// The name typed saved for `old`; the same name closes the field with nothing changed.
    private func save(_ old: String) {
        guard let new = clean(name), !saving else { return }
        guard new != old else { return renaming = nil }
        saving = true
        Task {
            await rename(old, new)
            saving = false
            renaming = nil
        }
    }
}
