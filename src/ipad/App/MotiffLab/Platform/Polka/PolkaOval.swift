import SwiftUI

/// The controls in one row over a list are plates of one height, 44 (kit rules, «Библиотека: плотный список», «Над списком»;
/// canvas L2-01, L2-02, L2-04): a list that names its value on one line («Композитор: все», `PolkaOvalMenu`) and a
/// button («Выбрать», «Отбор»), on `paper` with `shadow.pill` and no frame; one that narrows the list now (`on`) in the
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

    /// The plate round its words in a state, for the style, the list's closed face and the gallery.
    static func look<Label: View>(on: Bool, state: PolkaControlState = PolkaControlState(), @ViewBuilder label: () -> Label) -> some View {
        let ink = on ? PolkaColor.app : PolkaColor.ink
        let ground = on ? PolkaColor.appBg : PolkaColor.paper
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return label()
            .polkaText(PolkaType.cardComposer)
            .lineLimit(1)
            .foregroundStyle(state.enabled ? ink : PolkaColor.nodata)
            .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.controlCompact)
            .background { shape.fill(state.pressed ? PolkaColor.surface2 : ground).polkaShadow(PolkaShadow.pill) }
            .overlay { shape.strokeBorder(on ? PolkaColor.app : Color.clear, lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}

/// A list closed to a plate, its caption and its value on one line, or its `icon` and the value alone («По названию»);
/// open, the system's menu of `items`. A value too long for the row ends in «…». VoiceOver reads the caption, then the
/// value.
struct PolkaOvalMenu<Items: View>: View {
    let caption: String
    let value: String
    var icon: PolkaIconName?
    var on = false
    @ViewBuilder let items: () -> Items

    var body: some View {
        Menu(content: items) {
            PolkaOvalStyle.look(on: on) {
                PolkaOvalFace(caption: caption, value: value, icon: icon)
            }
        }
        .menuIndicator(.hidden)
        .polkaListTouch(nil)
        .tint(PolkaColor.ink)
        // The closed list takes the new value's width at once: animated, the system cuts the words until it ends.
        .animation(nil, value: value)
        .accessibilityLabel(caption)
        .accessibilityValue(value)
    }
}

/// The words of a list closed to a plate, for the system's menu and for a list of the kit's own (`PolkaOvalStyle` with no
/// `sides`).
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
