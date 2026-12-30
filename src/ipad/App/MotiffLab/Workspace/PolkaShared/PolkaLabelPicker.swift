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
/// them the field «Найти или написать свою метку». While something is typed the chips are the labels that hold the words
/// (music-core's search: ё as е, any letter case) and «Создать «…»» for a name no label has; Return puts the one label the
/// words name, or creates it. A name takes `PolkaLabelWords.nameLimit` characters. The names are the musician's; nothing
/// here proposes one of its own.
struct PolkaLabelPicker: View {
    /// The most names last used the popover offers beside the place's own; the rest are found by typing.
    static let recentShown = 8

    /// «Метка приёма · 10–13».
    let title: String
    /// The labels on the place, in the order they were put, and the names last used, the latest first.
    let on: [String]
    let recent: [String]
    let text: UIText
    /// music-core's search of the library's labels for what is typed.
    let search: (String) async -> LabelSearchAnswer
    let toggle: (String) -> Void
    @State private var typed = ""
    @State private var found = LabelSearchAnswer()
    @FocusState private var focused: Bool
    @Environment(\.polkaPopoverWidth) private var room

    /// How wide it is in a popover that may be `room` wide (nil outside one).
    static func width(in room: CGFloat?) -> CGFloat { min(PolkaMeasure.labelPopoverWidth, room ?? PolkaMeasure.labelPopoverWidth) }

    /// The chips' names: the place's own, then the names last used that are not on it, the first `recentShown`.
    static func offered(on: [String], recent: [String]) -> [String] {
        on + recent.filter { !on.contains($0) }.prefix(recentShown)
    }

    var body: some View {
        let chips = typed.isEmpty ? Self.offered(on: on, recent: recent) : found.found
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Text(title).polkaText(PolkaType.titleItem).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !chips.isEmpty {
                PolkaFlow(spacing: PolkaSpace.sm) {
                    ForEach(chips, id: \.self) { name in
                        PolkaLabelChip(name: name, on: on.contains(name)) { toggle(name) }
                    }
                }
            }
            if !typed.isEmpty, let create = found.create { creating(create) }
            field
        }
        .padding(PolkaSpace.sm)
        .frame(width: Self.width(in: room), alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-label-picker")
        .onChange(of: typed) { _, now in
            let cut = PolkaLabelWords.limited(now)
            if cut != now { typed = cut }
        }
        .task(id: typed) { found = await search(typed) }
    }

    private var field: some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.plus, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
            TextField(text["polkaPiece.label.field"], text: $typed)
                .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                .focused($focused)
                .submitLabel(.done)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit(submit)
                .accessibilityLabel(text["polkaPiece.label.field"])
        }
        .padding(.horizontal, PolkaSpace.md)
        .polkaField(focused: focused, opensEmpty: true)
    }

    private func creating(_ name: String) -> some View {
        Button {
            add(name)
        } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.plus, size: PolkaMeasure.iconMedium)
                Text(text.format("polkaPiece.label.create", name)).polkaText(PolkaType.label)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityIdentifier("ml-label-create")
    }

    /// A label put on the place by its typed name: the field is clean again and the keyboard goes, so the notes are seen.
    private func add(_ name: String) {
        toggle(name)
        typed = ""
        focused = false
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
