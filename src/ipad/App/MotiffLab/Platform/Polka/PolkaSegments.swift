import SwiftUI

/// Segments (kit rules, «Компоненты и состояния»; `size.segment-group`, `size.segment`): a group in a `control-border`
/// frame, 52 high, of segments 44 high, their titles in the `label` style or `type`; the chosen one filled (`on-ledge`
/// with `ledge` text on the shelf, `ink` with `paper` text on paper, canvas B-96, B-102), its title in `chosenType` where
/// one is given (the speed's presets: `typography.preset`, 700 when chosen), and read by VoiceOver as selected. None is
/// chosen while the selection is none of the options (a speed of 95 % among the presets 50 … 110). The group is named
/// for VoiceOver («Какая рука звучит»).
struct PolkaSegments<Value: Hashable>: View {
    let name: String
    let options: [PolkaOption<Value>]
    @Binding var selection: Value
    var surface: PolkaSurface = .paper
    var type = PolkaType.label
    var chosenType: PolkaTextStyle?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        HStack(spacing: PolkaSpace.xxs) {
            ForEach(options) { option in
                let chosen = option.value == selection
                Button { selection = option.value } label: {
                    let title = Text(option.title).polkaText(chosen ? chosenType ?? type : type).lineLimit(1)
                    // The room beside the title gives way before the title does: seven steps of «Скорость» share a
                    // popover's width, and «100» was cut to «…» between its sides (screens of 16 December).
                    ViewThatFits(in: .horizontal) {
                        title.padding(.horizontal, PolkaSpace.md)
                        title
                    }
                    .frame(maxWidth: .infinity, minHeight: PolkaSize.segment)
                }
                .buttonStyle(PolkaSegmentStyle(chosen: chosen, surface: surface))
                .polkaSelected(chosen)
                .accessibilityLabel(option.spoken ?? option.title)
            }
        }
        .padding(PolkaSpace.xs)
        .frame(minHeight: PolkaSize.segmentGroup)
        .background(surface.raised, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }
}

/// One segment's colours in each state.
struct PolkaSegmentStyle: ButtonStyle {
    let chosen: Bool
    let surface: PolkaSurface

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(chosen: chosen, surface: surface, state: state) { configuration.label }
        }
    }

    static func look<Label: View>(chosen: Bool, surface: PolkaSurface, state: PolkaControlState,
                                  @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.sm)
        let fill = chosen ? surface.chosenFill : state.pressed ? surface.pressedRaised : Color.clear
        let ink = !state.enabled ? PolkaColor.nodata : chosen ? surface.chosenInk : surface.ink
        return label()
            .foregroundStyle(ink)
            .background(fill, in: shape)
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.sm)
    }
}
