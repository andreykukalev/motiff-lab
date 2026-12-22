import SwiftUI

/// A label's name as a chip (kit «Полка», «Метки приёмов»: «Имя метки везде рукописным шрифтом»; canvas T-01): the
/// musician's word by hand in a touch target, in pencil after the kit's tag, `paper` in a `control-border` frame; on
/// the place, checked and in `ink`, `surface-3` in an `ink` frame, read as selected. A touch puts the label on the place or takes it off.
struct PolkaLabelChip: View {
    let name: String
    let on: Bool
    let toggle: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        Button(action: toggle) {
            HStack(spacing: PolkaMeasure.labelSignGap) {
                PolkaIcon(on ? .check : .mtag, size: PolkaMeasure.labelSignIcon).foregroundStyle(PolkaColor.ink)
                Text(name).polkaText(PolkaType.handMark.sized(PolkaMeasure.labelChipText)).lineLimit(1)
                    .foregroundStyle(on ? PolkaColor.ink : PolkaColor.pencil)
            }
            .padding(.horizontal, PolkaSpace.md)
            .frame(minHeight: PolkaSize.touchMin)
            .background(on ? PolkaColor.surface3 : PolkaColor.paper, in: shape)
            .overlay {
                shape.strokeBorder(on ? PolkaColor.ink : PolkaColor.controlBorder,
                                   lineWidth: on ? PolkaMeasure.selectedBorder : PolkaMeasure.controlBorderWidth)
            }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(name)
        .polkaSelected(on)
    }
}

/// «Метка приёма» of the chosen place, the popover above the shelf (kit «Полка», «Метки приёмов»; canvas T-01; brief
/// 4.11.10): the place's own labels, checked, then the names last used, each a chip that a touch turns on or off; under
/// them «Найти или написать свою метку», which opens the dialog to type in (PolkaLabelWriting: the piece's screen
/// keeps its shape under the keyboard, so a field in a popover over the shelf would lie under it). The names are the
/// musician's; nothing here proposes one of its own.
struct PolkaLabelPicker: View {
    /// The most names last used the popover offers beside the place's own; the rest are found by typing.
    static let recentShown = 8

    /// «Метка приёма · такты 10–13».
    let title: String
    /// The labels on the place, in the order they were put, and the names last used, the latest first.
    let on: [String]
    let recent: [String]
    let text: UIText
    let toggle: (String) -> Void
    let write: () -> Void
    @Environment(\.polkaPopoverWidth) private var room

    /// The chips' names: the place's own, then the names last used that are not on it, the first `recentShown`.
    static func offered(on: [String], recent: [String]) -> [String] {
        on + recent.filter { !on.contains($0) }.prefix(recentShown)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Text(title).polkaText(PolkaType.titleItem).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            PolkaFlow(spacing: PolkaSpace.sm) {
                ForEach(Self.offered(on: on, recent: recent), id: \.self) { name in
                    PolkaLabelChip(name: name, on: on.contains(name)) { toggle(name) }
                }
            }
            Button(action: write) {
                HStack(spacing: PolkaSpace.sm) {
                    PolkaIcon(.search, size: PolkaMeasure.iconSmall)
                    Text(text["polkaPiece.label.field"]).polkaText(PolkaType.body).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(PolkaColor.textMuted)
                .padding(.horizontal, PolkaSpace.md)
                .polkaField(focused: false)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityIdentifier("ml-label-write")
        }
        .padding(PolkaSpace.sm)
        .frame(width: min(PolkaMeasure.labelPopoverWidth, room ?? PolkaMeasure.labelPopoverWidth), alignment: .leading)
        .accessibilityIdentifier("ml-label-picker")
    }
}

/// «Найти или написать свою метку» typed (kit «Полка», «Метки приёмов»; canvas T-01; brief 4.11.10): a dialog with
/// the field; as it is typed in, first the labels that hold the words (music-core's search: ё as е, any letter case),
/// each a chip that a touch turns on or off the place, then «Создать «…»» for a name no label has. A name takes
/// `PolkaLabelWords.nameLimit` characters. Return puts the one label the words name, or creates it.
struct PolkaLabelWriting: View {
    /// «Метка приёма · такты 10–13».
    let title: String
    /// The labels on the place now.
    let on: [String]
    let text: UIText
    /// music-core's search of the library's labels for what is typed.
    let search: (String) async -> LabelSearchAnswer
    let toggle: (String) -> Void
    let close: () -> Void
    @State private var typed = ""
    @State private var found = LabelSearchAnswer()
    @FocusState private var focused: Bool

    var body: some View {
        PolkaDialog(title: title, width: PolkaMeasure.dialogNarrowWidth, close: close) {
            PolkaCloseButton(title: text["polkaLibrary.close"], close: close)
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                TextField(text["polkaPiece.label.field"], text: $typed)
                    .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                    .focused($focused)
                    .submitLabel(.done)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit(submit)
                    .accessibilityLabel(text["polkaPiece.label.field"])
                    .padding(.horizontal, PolkaSpace.md)
                    .polkaField(focused: focused)
                if !found.found.isEmpty {
                    PolkaFlow(spacing: PolkaSpace.sm) {
                        ForEach(found.found, id: \.self) { name in
                            PolkaLabelChip(name: name, on: on.contains(name)) { toggle(name) }
                        }
                    }
                }
                if let create = found.create {
                    Button {
                        add(create)
                    } label: {
                        HStack(spacing: PolkaSpace.sm) {
                            PolkaIcon(.plus, size: PolkaMeasure.iconMedium)
                            Text(text.format("polkaPiece.label.create", create)).polkaText(PolkaType.label)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
                    }
                    .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
                    .accessibilityIdentifier("ml-label-create")
                }
            }
        } footer: {
            EmptyView()
        }
        .onAppear { focused = true }
        .onChange(of: typed) { _, now in
            let cut = PolkaLabelWords.limited(now)
            if cut != now { typed = cut }
        }
        .task(id: typed) { found = await search(typed) }
    }

    /// A new label put on the place, and the field cleared for another.
    private func add(_ name: String) {
        toggle(name)
        typed = ""
    }

    /// Return: the name to create is created; else the one label found that is not on the place yet is put.
    private func submit() {
        if let create = found.create {
            add(create)
        } else if found.found.count == 1, let only = found.found.first, !on.contains(only) {
            add(only)
        }
    }
}
