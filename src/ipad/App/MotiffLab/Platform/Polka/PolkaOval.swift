import SwiftUI

/// The controls in one row over a list are ovals of one height, 44 (canvas L2-01, L2-02, L2-04, B-59, B-60, B-143): a
/// list that names itself and its value on one line («Композитор: все», `PolkaOvalMenu`) and a button («Выбрать»,
/// «Отбор»), on `paper` in a `control-border` frame; one that narrows the list now (`on`) in the app's colours, its frame
/// and words `app` on `app-bg`. The segments standing in the row are drawn as an oval too (`PolkaSegments.oval`).
struct PolkaOvalStyle: ButtonStyle {
    var on = false

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(on: on, state: state) {
                configuration.label.padding(.horizontal, PolkaSpace.lg)
            }
        }
    }

    /// The oval round its words in a state, for the style, the list's closed face and the gallery.
    static func look<Label: View>(on: Bool, state: PolkaControlState = PolkaControlState(), @ViewBuilder label: () -> Label) -> some View {
        let ink = on ? PolkaColor.app : PolkaColor.ink
        let ground = on ? PolkaColor.appBg : PolkaColor.paper
        let frame = on ? PolkaColor.app : PolkaColor.controlBorder
        return label()
            .polkaText(PolkaType.label)
            .lineLimit(1)
            .foregroundStyle(state.enabled ? ink : PolkaColor.nodata)
            .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.controlCompact)
            .background(state.pressed ? PolkaColor.surface2 : ground, in: Capsule())
            .overlay { Capsule().strokeBorder(state.enabled ? frame : PolkaColor.hair, lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(Capsule())
            .polkaFocusRing(state.focused, cornerRadius: PolkaSize.controlCompact)
    }
}

/// A list closed to an oval, its caption and its value on one line; open, the system's menu of `items`. A value too long
/// for the row ends in «…». VoiceOver reads the caption, then the value.
struct PolkaOvalMenu<Items: View>: View {
    let caption: String
    let value: String
    var on = false
    @ViewBuilder let items: () -> Items

    var body: some View {
        Menu(content: items) {
            PolkaOvalStyle.look(on: on) {
                HStack(spacing: PolkaSpace.xs) {
                    Text(caption + ":").polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted).fixedSize()
                    Text(value)
                    PolkaIcon(.updown, size: PolkaMeasure.iconSmall)
                }
                .padding(.leading, PolkaSpace.lg)
                .padding(.trailing, PolkaSpace.md)
            }
        }
        .menuIndicator(.hidden)
        .tint(PolkaColor.ink)
        // The closed list takes the new value's width at once: animated, the system cuts the words until it ends.
        .animation(nil, value: value)
        .accessibilityLabel(caption)
        .accessibilityValue(value)
    }
}
