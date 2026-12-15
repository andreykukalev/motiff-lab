import SwiftUI

/// A switch (kit rules: the system's UISwitch; canvas B-65, B-96): its title in `label` with a caption under it, in a
/// row at least 48 high. On, off and unavailable, saying why. The switch takes `ink`, as the canvas draws it.
struct PolkaToggle: View {
    let title: String
    var detail: String?
    @Binding var isOn: Bool
    var unavailable: String?

    var body: some View {
        Toggle(isOn: $isOn) {
            PolkaTitleAndDetail(title: title, detail: detail, enabled: unavailable == nil)
        }
        .tint(PolkaColor.ink)
        .frame(minHeight: PolkaSize.control)
        .polkaUnavailable(unavailable)
    }
}

/// A row's title in `label` and its caption in `caption` under it, `nodata` both when the row cannot act.
struct PolkaTitleAndDetail: View {
    let title: String
    let detail: String?
    var enabled = true

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(title).polkaText(PolkaType.label).foregroundStyle(enabled ? PolkaColor.ink : PolkaColor.nodata)
            if let detail {
                Text(detail).polkaText(PolkaType.caption).foregroundStyle(enabled ? PolkaColor.textMuted : PolkaColor.nodata)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

/// A choice row (kit rules, «Компоненты и состояния»): 48 or more high, a circle on the left, a caption under the
/// title. Chosen, it has the kit's selected look on paper (an `ink` frame of 2 on `surface-selected`) and its circle a
/// dot, so the choice shows by shape as well as colour, and VoiceOver reads it as selected.
struct PolkaChoiceRow: View {
    let title: String
    var detail: String?
    let chosen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.md) {
                PolkaChoiceMark(chosen: chosen)
                PolkaTitleAndDetail(title: title, detail: detail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
        }
        .buttonStyle(PolkaChoiceRowStyle(chosen: chosen))
        .polkaSelected(chosen)
    }
}

/// The row's circle, the icon's large size: a `control-border` ring, or an `ink` ring with an `ink` dot when chosen.
struct PolkaChoiceMark: View {
    let chosen: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(chosen ? PolkaColor.ink : PolkaColor.controlBorder,
                                  lineWidth: chosen ? PolkaMeasure.selectedBorder : PolkaMeasure.controlBorderWidth)
            if chosen {
                Circle().fill(PolkaColor.ink).padding(PolkaMeasure.selectedBorder + PolkaSpace.xs)
            }
        }
        .frame(width: PolkaMeasure.iconLarge, height: PolkaMeasure.iconLarge)
        .accessibilityHidden(true)
    }
}

/// The choice row's fill and frame in each state.
struct PolkaChoiceRowStyle: ButtonStyle {
    let chosen: Bool

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(chosen: chosen, state: state) { configuration.label }
        }
    }

    static func look<Label: View>(chosen: Bool, state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        let fill = chosen ? PolkaColor.surfaceSelected : state.pressed ? PolkaColor.surface2 : PolkaColor.paper
        return label()
            .frame(minHeight: PolkaSize.control)
            .background(fill, in: shape)
            .overlay { shape.strokeBorder(chosen ? PolkaColor.ink : Color.clear, lineWidth: PolkaMeasure.selectedBorder) }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md, on: .paper)
    }
}

/// A drop-down list (kit rules, «Компоненты и состояния»; canvas B-57, B-59): 48 high in a `control-border` frame, its
/// caption over the value, which stands large; open, the system's menu lists the options with the chosen one ticked.
/// `marked` shows a choice that narrows what is listed (a filter set) with the kit's selected look on paper.
struct PolkaDropdown<Value: Hashable>: View {
    let caption: String
    let options: [PolkaOption<Value>]
    @Binding var selection: Value
    var marked = false

    var body: some View {
        Menu {
            Picker(caption, selection: $selection) {
                ForEach(options) { option in
                    Text(option.title).tag(option.value)
                }
            }
        } label: {
            PolkaDropdownFace(caption: caption, value: title, marked: marked)
        }
        .menuIndicator(.hidden)
        .tint(PolkaColor.ink)
        .accessibilityLabel(caption)
        .accessibilityValue(title)
    }

    private var title: String {
        options.first { $0.value == selection }?.title ?? ""
    }
}

/// What the closed list shows.
struct PolkaDropdownFace: View {
    let caption: String
    let value: String
    let marked: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        HStack(spacing: PolkaSpace.sm) {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(caption).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
                Text(value).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).lineLimit(1)
            }
            Spacer(minLength: 0)
            PolkaIcon(.updown, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
        }
        .padding(.horizontal, PolkaSpace.md)
        .padding(.vertical, PolkaSpace.xs)
        .frame(minHeight: PolkaSize.control)
        .background(marked ? PolkaColor.surfaceSelected : PolkaColor.paper, in: shape)
        .overlay {
            shape.strokeBorder(marked ? PolkaColor.ink : PolkaColor.controlBorder,
                               lineWidth: marked ? PolkaMeasure.selectedBorder : PolkaMeasure.controlBorderWidth)
        }
        .contentShape(shape)
    }
}
