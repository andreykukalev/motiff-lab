import SwiftUI

/// The kit's buttons on paper (kit rules, «Компоненты и состояния»): the main one (`ink`, `on-ink` text), the normal one
/// (white in a 1.5 `control-border` frame), the text one (underlined, no frame), the quiet one (`text-muted`, neither: «Очистить» at a
/// menu's heading, canvas SP-01) and the dangerous one (a normal one in
/// `danger`), in the `label` style, 48 high, 44 in a panel, corners `radius.md`. A button names its action whole, a verb
/// and its object («Получить Pro»); the caller gives the words, and the buttons of one row are one height.
struct PolkaButtonStyle: PolkaPressable {
    enum Kind: Sendable { case main, normal, text, quiet, danger }
    /// Where the button stands: anywhere (48), in a panel (44) or under the fields of a sign-in window, as high as they are (50).
    enum Place: Sendable { case screen, panel, signIn }

    let kind: Kind
    var place: Place = .screen
    /// The room at the words' two sides: less only where a narrow window would cut the words (PolkaPieceOwnTempo).
    var sides = PolkaSpace.lg

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        Self.look(kind, place: place, sides: sides, state: state) { label }
    }

    /// The button in a state, for the style and for the gallery, which shows the states a finger cannot hold.
    static func look<Label: View>(_ kind: Kind, place: Place = .screen, sides: CGFloat = PolkaSpace.lg, state: PolkaControlState,
                                  @ViewBuilder label: () -> Label) -> some View {
        label()
            .polkaText(PolkaType.label)
            .underline(kind == .text)
            .foregroundStyle(ink(kind, state))
            .padding(.horizontal, sides)
            .frame(minWidth: PolkaSize.touchMin, minHeight: height(place))
            .modifier(PolkaButtonGround(kind: kind, state: state))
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
        case .main: return PolkaColor.onInk
        case .normal, .text: return PolkaColor.ink
        case .quiet: return PolkaColor.textMuted
        case .danger: return PolkaColor.danger
        }
    }
}

/// The button's ground: the main one `ink` with no frame, `state.primary-pressed` while the finger is on it (kit rules, «Нажатие и
/// включение»); the others the ground of whatever is pressed (`polkaFace`) in a `control-border` frame, `line` when the button cannot
/// act; a text one and a quiet one have neither.
private struct PolkaButtonGround: ViewModifier {
    let kind: PolkaButtonStyle.Kind
    let state: PolkaControlState

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        if kind == .main, state.enabled {
            content.background(state.pressed ? PolkaColor.statePrimaryPressed : PolkaColor.ink, in: shape)
        } else {
            content.polkaFace(pressed: state.pressed, quiet: kind == .text || kind == .quiet, line: state.enabled ? PolkaColor.controlBorder : PolkaColor.line,
                              lineWidth: PolkaMeasure.controlBorderWidth, in: shape)
        }
    }
}

extension PrimitiveButtonStyle where Self == PolkaButtonStyle {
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
