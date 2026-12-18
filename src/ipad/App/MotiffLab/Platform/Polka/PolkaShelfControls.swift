import SwiftUI

/// The shelf of a piece screen (kit rules, «Области», «Компоненты и состояния» and «Платформа и экран»; canvas B-62,
/// B-145, P-01): dark, always at the bottom, 72 high in one row in landscape, 124 in two rows of Play's height in
/// portrait (nothing goes into «Ещё»). The place's block stands first, a `ledge-3` divider after it, then what the
/// screen puts in the first row; `second` is the portrait's second row, from its left.
struct PolkaShelfRows<Place: View, First: View, Second: View>: View {
    let landscape: Bool
    let place: () -> Place
    let first: () -> First
    let second: () -> Second

    init(landscape: Bool, @ViewBuilder place: @escaping () -> Place, @ViewBuilder first: @escaping () -> First,
         @ViewBuilder second: @escaping () -> Second) {
        self.landscape = landscape
        self.place = place
        self.first = first
        self.second = second
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: PolkaSpace.sm) {
                place()
                Rectangle().fill(PolkaColor.ledge3).frame(width: PolkaSize.lineWidth, height: PolkaSize.touchMin)
                    .accessibilityHidden(true)
                first()
            }
            .frame(height: landscape ? PolkaSize.shelf : PolkaSize.play)
            if !landscape {
                HStack(spacing: PolkaSpace.sm) {
                    second()
                    Spacer(minLength: 0)
                }
                .frame(height: PolkaSize.play)
            }
        }
        .padding(.horizontal, PolkaSpace.md)
        .frame(height: PolkaSize.shelfHeight(landscape: landscape))
        .background(PolkaColor.ledge.ignoresSafeArea(edges: .bottom))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-shelf")
    }
}

extension PolkaSize {
    /// The shelf's height: one row in landscape, two in portrait (`size.shelf`, `size.shelf-portrait`).
    static func shelfHeight(landscape: Bool) -> CGFloat {
        landscape ? shelf : shelfPortrait
    }
}

/// An item of the shelf (kit rules, «Компоненты и состояния»): 68×60, an icon of 26 over its `shelf-label`, `on-ledge`
/// on the dark shelf; pressed `ledge-2`, selected in brass with a 22×3 bar under the label, `nodata` when it cannot act.
/// With a `detail` it is the wide item of 17.12 («Такт до места», «Добавить такт N»; kit «Курсор звука, место и что
/// звучит», C-04, C-05): 110 wide, an icon of 22, the label and under it the detail in `shelf-sub`, `on-ledge-muted`.
/// With an accessibility text size the words go and the icon stays, VoiceOver still reading the name (kit rules,
/// «Размер текста», предложено). A VoiceOver name starts with the visible label («Повтор, играть место по кругу»), or is
/// the label alone with the rest in `hint` (17.12: «Добавить такт 9», «место станет тактами 5–9»); `toggle` reads it as
/// a switch, on while `selected`. Voice Control takes the visible label alone.
struct PolkaShelfItem: View {
    let icon: PolkaIconName
    let title: String
    var detail: String?
    var spoken: String?
    var hint: String?
    var toggle = false
    var selected = false
    var unavailable: String?
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let words = !typeSize.isAccessibilitySize
        Button(action: action) {
            PolkaShelfItemFace(icon: icon, title: words ? title : nil, detail: words ? detail : nil, wide: detail != nil, selected: selected)
        }
        .buttonStyle(PolkaShelfItemStyle(selected: selected, wide: detail != nil))
        .polkaUnavailable(unavailable, hint: hint)
        .accessibilityLabel(spoken ?? title)
        .accessibilityInputLabels([title])
        .accessibilityAddTraits(toggle ? .isToggle : [])
        .polkaSelected(selected)
    }
}

/// What an item shows: the icon, the label, the wide item's detail and the selection's bar (clear while not selected,
/// so nothing moves).
struct PolkaShelfItemFace: View {
    let icon: PolkaIconName
    let title: String?
    var detail: String?
    var wide = false
    let selected: Bool

    var body: some View {
        VStack(spacing: wide ? PolkaSpace.xxs : PolkaSpace.xs) {
            PolkaIcon(icon, size: wide ? PolkaMeasure.iconLarge : PolkaMeasure.iconShelf)
            if let title {
                Text(title).polkaText(PolkaType.shelfLabel).lineLimit(1)
            }
            if let detail {
                Text(detail).polkaText(PolkaType.shelfSub).foregroundStyle(PolkaColor.onLedgeMuted).lineLimit(1)
            }
            Capsule()
                .fill(selected ? PolkaColor.brass : Color.clear)
                .frame(width: PolkaMeasure.selectedBarWidth, height: PolkaMeasure.selectedBarHeight)
        }
        .padding(.horizontal, PolkaSpace.xs)
    }
}

/// The item's colours in each state; `wide` for the item with a detail.
struct PolkaShelfItemStyle: ButtonStyle {
    let selected: Bool
    var wide = false

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(selected: selected, wide: wide, state: state) { configuration.label }
        }
    }

    static func look<Label: View>(selected: Bool, wide: Bool = false, state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        let ink = !state.enabled ? PolkaColor.nodata : selected ? PolkaColor.brass : PolkaColor.onLedge
        return label()
            .foregroundStyle(ink)
            .frame(minWidth: wide ? PolkaSize.shelfItemWide : PolkaMeasure.shelfItemWidth, minHeight: PolkaMeasure.shelfItemHeight)
            .background(state.pressed ? PolkaColor.ledge2 : Color.clear, in: shape)
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}

/// Play (kit rules, «Компоненты и состояния»): a brass circle of 58 with the icon in `on-brass`, play or pause as the
/// sound goes. It cannot act in `nodata` on no fill with a `hair` ring, as the kit's «Недоступное» says for any
/// control; while the finger is on it, it takes `state.play-pressed` («Нажатие и включение»).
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
        let fill = !state.enabled ? Color.clear : state.pressed ? PolkaColor.statePlayPressed : PolkaColor.brass
        return label()
            .foregroundStyle(state.enabled ? PolkaColor.onBrass : PolkaColor.nodata)
            .frame(width: PolkaSize.play, height: PolkaSize.play)
            .background(fill, in: Circle())
            .overlay { Circle().strokeBorder(state.enabled ? Color.clear : PolkaColor.hair, lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(Circle())
            .polkaFocusRing(state.focused, cornerRadius: PolkaSize.play / 2)
    }
}

/// A button of the shelf with its words (canvas B-145: «Отсюда» in a `control-border` frame, «Досюда» on brass while the
/// segment waits for its end; B-10 «Метка», «Спросить»): 48 high, corners `radius.md`, the `label` style. `prominent`
/// is the brass one: the step the musician is in the middle of, which its words say too. Pressed `ledge-2`, on brass
/// `state.play-pressed` (kit rules, «Нажатие и включение»); it cannot act in `nodata` with a `hair` frame. The canvas
/// draws an icon before «Отсюда» and «Досюда» that the kit's 78 lack, so it has words alone until the kit has them.
/// VoiceOver reads `spoken`; Voice Control takes the visible words.
struct PolkaShelfButton: View {
    let title: String
    var spoken: String?
    var prominent = false
    var unavailable: String?
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .buttonStyle(PolkaShelfButtonStyle(prominent: prominent))
            .polkaUnavailable(unavailable)
            .accessibilityLabel(spoken ?? title)
            .accessibilityInputLabels([title])
    }
}

struct PolkaShelfButtonStyle: ButtonStyle {
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(prominent: prominent, state: state) { configuration.label }
        }
    }

    static func look<Label: View>(prominent: Bool, state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        let brass = prominent && state.enabled
        let fill = brass ? (state.pressed ? PolkaColor.statePlayPressed : PolkaColor.brass) : state.pressed ? PolkaColor.ledge2 : Color.clear
        let ink = !state.enabled ? PolkaColor.nodata : brass ? PolkaColor.onBrass : PolkaColor.onLedge
        let frame = !state.enabled ? PolkaColor.hair : brass ? Color.clear : PolkaColor.controlBorder
        return label()
            .polkaText(PolkaType.label)
            .lineLimit(1)
            .foregroundStyle(ink)
            .padding(.horizontal, PolkaSpace.lg)
            .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.control)
            .background(fill, in: shape)
            .overlay { shape.strokeBorder(frame, lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}
