import SwiftUI

/// The kit's buttons on paper (kit rules, «Компоненты и состояния»): the main one (`ink`, `paper` text), the normal one
/// (`paper` in a 1.5 `control-border` frame), the text one (underlined, no frame) and the dangerous one (a normal one in
/// `danger`), in the `label` style, 48 high, 44 in a panel, corners `radius.md`. A button names its action whole, a verb
/// and its object («Получить Pro»); the caller gives the words, and the buttons of one row are one height.
struct PolkaButtonStyle: ButtonStyle {
    enum Kind: Sendable { case main, normal, text, danger }
    /// Where the button stands: anywhere (48), in a panel (44) or under the fields of a sign-in window, as high as they are (50).
    enum Place: Sendable { case screen, panel, signIn }

    let kind: Kind
    var place: Place = .screen
    /// The room at the words' two sides: less only where a narrow window would cut the words (PolkaPencilCapsule).
    var sides = PolkaSpace.lg

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(kind, place: place, sides: sides, state: state) { configuration.label }
        }
    }

    /// The button in a state, for the style and for the gallery, which shows the states a finger cannot hold.
    static func look<Label: View>(_ kind: Kind, place: Place = .screen, sides: CGFloat = PolkaSpace.lg, state: PolkaControlState,
                                  @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return label()
            .polkaText(PolkaType.label)
            .underline(kind == .text)
            .foregroundStyle(ink(kind, state))
            .padding(.horizontal, sides)
            .frame(minWidth: PolkaSize.touchMin, minHeight: height(place))
            .background(fill(kind, state), in: shape)
            .overlay { shape.strokeBorder(frame(kind, state), lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }

    private static func height(_ place: Place) -> CGFloat {
        switch place {
        case .screen: PolkaSize.control
        case .panel: PolkaSize.controlCompact
        case .signIn: PolkaSize.signinField
        }
    }

    /// Text: `nodata` when the button cannot act (kit rules, «Недоступное»).
    private static func ink(_ kind: Kind, _ state: PolkaControlState) -> Color {
        guard state.enabled else { return PolkaColor.nodata }
        switch kind {
        case .main: return PolkaColor.paper
        case .normal, .text: return PolkaColor.ink
        case .danger: return PolkaColor.danger
        }
    }

    /// Fill: pressed is `surface-2` on paper, and `state.primary-pressed` for the main one while the finger is on it (kit
    /// rules, «Нажатие и включение»).
    private static func fill(_ kind: Kind, _ state: PolkaControlState) -> Color {
        if kind == .main && state.enabled { return state.pressed ? PolkaColor.statePrimaryPressed : PolkaColor.ink }
        if state.pressed { return PolkaColor.surface2 }
        return kind == .text ? Color.clear : PolkaColor.paper
    }

    /// Frame: `control-border`, `hair` when the button cannot act, none on a text button.
    private static func frame(_ kind: Kind, _ state: PolkaControlState) -> Color {
        if kind == .text { return Color.clear }
        if !state.enabled { return PolkaColor.hair }
        return kind == .main ? Color.clear : PolkaColor.controlBorder
    }
}

extension ButtonStyle where Self == PolkaButtonStyle {
    /// `.buttonStyle(.polka(.main))`, `.buttonStyle(.polka(.normal, place: .panel))`.
    static func polka(_ kind: PolkaButtonStyle.Kind, place: PolkaButtonStyle.Place = .screen, sides: CGFloat = PolkaSpace.lg) -> PolkaButtonStyle {
        PolkaButtonStyle(kind: kind, place: place, sides: sides)
    }
}

extension View {
    /// A text button, or a row of them, that starts a column of words: its words stand on the column's edge, and the room
    /// around them (its touch and its pressed ground) reaches outside the column.
    func polkaTextButtonAtColumnStart() -> some View {
        padding(.leading, -PolkaSpace.lg)
    }
}
