import SwiftUI

/// An item of the shelf (kit rules, «Компоненты и состояния»): 68×60, an icon of 26 over its `shelf-label`, `on-ledge`
/// on the dark shelf; pressed `ledge-2`, selected in brass with a 22×3 bar under the label, `nodata` when it cannot act.
/// With an accessibility text size the label goes and the icon stays, VoiceOver still reading the name (kit rules,
/// «Размер текста», предложено). A VoiceOver name starts with the visible label («±1 такт, слушать с тактом до и после»).
struct PolkaShelfItem: View {
    let icon: PolkaIconName
    let title: String
    var spoken: String?
    var selected = false
    var unavailable: String?
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            PolkaShelfItemFace(icon: icon, title: typeSize.isAccessibilitySize ? nil : title, selected: selected)
        }
        .buttonStyle(PolkaShelfItemStyle(selected: selected))
        .polkaUnavailable(unavailable)
        .accessibilityLabel(spoken ?? title)
        .polkaSelected(selected)
    }
}

/// What an item shows: the icon, the label and the selection's bar (clear while not selected, so nothing moves).
struct PolkaShelfItemFace: View {
    let icon: PolkaIconName
    let title: String?
    let selected: Bool

    var body: some View {
        VStack(spacing: PolkaSpace.xs) {
            PolkaIcon(icon, size: PolkaMeasure.iconShelf)
            if let title {
                Text(title).polkaText(PolkaType.shelfLabel).lineLimit(1)
            }
            Capsule()
                .fill(selected ? PolkaColor.brass : Color.clear)
                .frame(width: PolkaMeasure.selectedBarWidth, height: PolkaMeasure.selectedBarHeight)
        }
        .padding(.horizontal, PolkaSpace.xs)
    }
}

/// The item's colours in each state.
struct PolkaShelfItemStyle: ButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(selected: selected, state: state) { configuration.label }
        }
    }

    static func look<Label: View>(selected: Bool, state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        let ink = !state.enabled ? PolkaColor.nodata : selected ? PolkaColor.brass : PolkaColor.onLedge
        return label()
            .foregroundStyle(ink)
            .frame(minWidth: PolkaMeasure.shelfItemWidth, minHeight: PolkaMeasure.shelfItemHeight)
            .background(state.pressed ? PolkaColor.ledge2 : Color.clear, in: shape)
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md, on: .shelf)
    }
}

/// Play (kit rules, «Компоненты и состояния»): a brass circle of 58 with the icon in `on-brass`, play or pause as the
/// sound goes. It cannot act in `nodata` on no fill with a `hair` ring, as the kit's «Недоступное» says for any
/// control; pressed it takes `edge`, the kit giving no pressed value for brass (a question for Andrei).
struct PolkaPlayButton: View {
    let playing: Bool
    /// What it does now, the caller's words: «Слушать место», «Пауза».
    let title: String
    var unavailable: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PolkaIcon(playing ? .pause : .play, size: PolkaMeasure.iconShelf)
        }
        .buttonStyle(PolkaPlayStyle())
        .polkaUnavailable(unavailable)
        .accessibilityLabel(title)
    }
}

struct PolkaPlayStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(state: state) { configuration.label }
        }
    }

    static func look<Label: View>(state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let fill = !state.enabled ? Color.clear : state.pressed ? PolkaColor.edge : PolkaColor.brass
        return label()
            .foregroundStyle(state.enabled ? PolkaColor.onBrass : PolkaColor.nodata)
            .frame(width: PolkaSize.play, height: PolkaSize.play)
            .background(fill, in: Circle())
            .overlay { Circle().strokeBorder(state.enabled ? Color.clear : PolkaColor.hair, lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(Circle())
            .polkaFocusRing(state.focused, cornerRadius: PolkaSize.play / 2, on: .shelf)
    }
}
