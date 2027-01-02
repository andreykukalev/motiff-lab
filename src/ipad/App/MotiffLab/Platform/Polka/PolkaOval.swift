import SwiftUI

/// The controls in one row over a list are plates of one height, 44 (kit rules, «Библиотека: плотный список», «Над списком»;
/// canvas L2-01, L2-02, L2-04): a list that names its value on one line («Композитор: все», `PolkaOvalMenu`) and a
/// button («Выбрать», «Отбор»), white as whatever is pressed; one that narrows the list now (`on`) in the
/// app's colours, its frame and words `app` on `app-bg`.
struct PolkaOvalStyle: PolkaPressable {
    var on = false
    /// The room at the words' two sides; none round a `PolkaOvalFace`, which has its own.
    var sides = PolkaSpace.lg

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        Self.look(on: on, state: state) {
            label.padding(.horizontal, sides)
        }
    }

    /// The plate round its words in a state, for the style and the gallery.
    static func look<Label: View>(on: Bool, state: PolkaControlState = PolkaControlState(), @ViewBuilder label: () -> Label) -> some View {
        let ink = on ? PolkaColor.app : PolkaColor.ink
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return label()
            .polkaText(PolkaType.cardComposer)
            .lineLimit(1)
            .foregroundStyle(state.enabled ? ink : PolkaColor.nodata)
            .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.controlCompact)
            .background { if on, !state.pressed { shape.fill(PolkaColor.appBg) } }
            .polkaFace(pressed: state.pressed, quiet: on, in: shape)
            .overlay { if on { shape.strokeBorder(PolkaColor.app, lineWidth: PolkaMeasure.controlBorderWidth).allowsHitTesting(false) } }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}

/// A list closed to a plate, its caption and its value on one line, or its `icon` and the value alone («По названию»);
/// open, the kit's list of `options` under it (`polkaMenu`). A value too long for the row ends in «…». VoiceOver reads the
/// caption, then the value.
struct PolkaOvalMenu<Value: Hashable>: View {
    let caption: String
    /// The value as the plate says it.
    let value: String
    var icon: PolkaIconName?
    var on = false
    let options: [PolkaOption<Value>]
    @Binding var selection: Value
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            PolkaOvalFace(caption: caption, value: value, icon: icon)
        }
        .buttonStyle(PolkaOvalStyle(on: on, sides: 0))
        // The closed list takes the new value's width at once.
        .animation(nil, value: value)
        .accessibilityLabel(caption)
        .accessibilityValue(value)
        .polkaMenu(isPresented: $open) { PolkaMenuChoices(options: options, selection: $selection, open: $open) }
    }
}

/// The words of a list closed to a plate (`PolkaOvalStyle` with no `sides`).
struct PolkaOvalFace: View {
    let caption: String
    let value: String
    var icon: PolkaIconName?

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            if let icon {
                PolkaIcon(icon, size: PolkaMeasure.iconSmall)
                Text(value)
            } else {
                Text(caption + ":").fixedSize()
                Text(value).polkaText(PolkaType.preset)
            }
            PolkaIcon(.down, size: PolkaMeasure.iconSmall)
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.md)
    }
}
