import SwiftUI

// The theme the kit «Полка» draws in and the two surfaces its controls stand on. What decides a colour by place or
// state is here once, so the components never pick a colour of their own.

/// The theme the musician picks (brief 4.15.2: light, dark or as the device), as the device by default (kit rules,
/// «Тёмная тема»). Where the choice is kept belongs to the settings' screen; this only names it and maps it to SwiftUI.
enum PolkaAppearance: String, CaseIterable, Sendable {
    case system, light, dark

    /// What `preferredColorScheme` takes: nil follows the device.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Where a control stands: on paper (the notes, panels, cards, the library) or on the dark shelf at the bottom.
/// Kit rules, «Общие правила состояний»: pressed is `surface-2` on paper and `ledge-2` on the shelf; selected on the
/// shelf is brass with a bar, on paper an ink frame on `surface-selected`.
enum PolkaSurface: Sendable {
    case paper, shelf

    /// Text and icons.
    var ink: Color { self == .paper ? PolkaColor.ink : PolkaColor.onLedge }
    /// Secondary text: captions, the bars of a place.
    var muted: Color { self == .paper ? PolkaColor.textMuted : PolkaColor.onLedgeMuted }
    /// A pressed control's fill.
    var pressed: Color { self == .paper ? PolkaColor.surface2 : PolkaColor.ledge2 }
    /// The fill of a group that stands out of its surface: the tempo's field and the segments (tokens.json, `ledge-2`:
    /// «поле темпа, сегменты»).
    var raised: Color { self == .paper ? PolkaColor.paper : PolkaColor.ledge2 }
    /// A pressed control inside a raised group, which already has the plain pressed fill on the shelf: there the tempo's
    /// − and + take `state.stepper-pressed` (kit rules, «Нажатие и включение»), and the group's other parts the same.
    var pressedRaised: Color { self == .paper ? PolkaColor.surface2 : PolkaColor.stateStepperPressed }
    /// The chosen segment's fill and its text (kit: on the shelf `on-ledge` with `ledge` text; canvas B-96, B-102: on
    /// paper `ink` with `paper` text).
    var chosenFill: Color { self == .paper ? PolkaColor.ink : PolkaColor.onLedge }
    var chosenInk: Color { self == .paper ? PolkaColor.paper : PolkaColor.ledge }
}

/// What a control shows of its state: pressed (from its button), enabled and keyboard focus (from the environment).
struct PolkaControlState: Equatable, Sendable {
    var pressed = false
    var enabled = true
    var focused = false
}

/// A button style's body that reads the enabled and focus states from the environment once and hands them, with the
/// press, to `draw`; the gallery draws a state by calling a style's look with a state of its own.
struct PolkaStateReader<Content: View>: View {
    let pressed: Bool
    let draw: (PolkaControlState) -> Content
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused

    init(pressed: Bool, @ViewBuilder draw: @escaping (PolkaControlState) -> Content) {
        self.pressed = pressed
        self.draw = draw
    }

    var body: some View {
        draw(PolkaControlState(pressed: pressed, enabled: enabled, focused: focused))
    }
}

/// A plain control's press on its surface (an icon button: close, ±, a neighbour): its fill when pressed, its focus ring.
struct PolkaPressStyle: ButtonStyle {
    let surface: PolkaSurface
    var cornerRadius = PolkaRadius.sm
    var raised = false

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            configuration.label
                .foregroundStyle(state.enabled ? surface.ink : PolkaColor.nodata)
                .background(state.pressed ? (raised ? surface.pressedRaised : surface.pressed) : Color.clear,
                            in: RoundedRectangle(cornerRadius: cornerRadius))
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
                .polkaFocusRing(state.focused, cornerRadius: cornerRadius)
        }
    }
}

/// The keyboard's focus ring (kit rules, «Нажатие и включение», Andrei's answer of 15 December): in the light theme the
/// iPad's own, in the dark one a ring of `dark.focus`, 3 pt with a 2 pt gap round the control («Общие правила состояний»,
/// предложено), in place of the system's halo.
private struct PolkaFocusRing: ViewModifier {
    let focused: Bool
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var scheme

    private static let darkFocus = Color(polka: PolkaPalette.darkFocus)

    func body(content: Content) -> some View {
        let outset = PolkaMeasure.focusGap + PolkaMeasure.focusRing / 2
        let drawn = scheme == .dark
        return content
            .overlay {
                if drawn && focused {
                    RoundedRectangle(cornerRadius: cornerRadius + outset)
                        .stroke(Self.darkFocus, lineWidth: PolkaMeasure.focusRing)
                        .padding(-outset)
                }
            }
            .focusEffectDisabled(drawn)
    }
}

/// What stands on `surface-selected` takes the light theme's colours in both themes (B4 of the 1.22 screen check): the
/// token has no dark value, so the kit draws it with its light one (kit rules, «Тёмная тема»: a token without a dark pair
/// takes the light value), and the ink on it must be the light pair's too, or it is light on light. Until the kit gives
/// a dark value (Q5 of that check), this is the one place that says so.
private struct PolkaOnSelected: ViewModifier {
    let selected: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.environment(\.colorScheme, selected ? .light : scheme)
    }
}

extension View {
    /// A view drawn on `surface-selected` while `selected`: its ink, frame and marks in the light theme's colours, as
    /// the surface is (`PolkaOnSelected`). Applied over the background; a focus ring drawn inside it (the library
    /// card's press style) takes the light pair too.
    func polkaOnSelected(_ selected: Bool) -> some View {
        modifier(PolkaOnSelected(selected: selected))
    }

    /// The keyboard's focus ring round a control of the kit: the system's in the light theme, the kit's in the dark.
    func polkaFocusRing(_ focused: Bool, cornerRadius: CGFloat) -> some View {
        modifier(PolkaFocusRing(focused: focused, cornerRadius: cornerRadius))
    }

    /// The trait VoiceOver reads for a chosen item (kit rules: «передаётся признаком selected, не только цветом»).
    func polkaSelected(_ selected: Bool) -> some View {
        accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// A control that cannot act says why, beside it or in its hint (kit rules, «Недоступное»): off while `reason` is
    /// given, which VoiceOver reads as the hint in place of the one it has while it can act (`hint`).
    func polkaUnavailable(_ reason: String?, hint: String = "") -> some View {
        disabled(reason != nil)
            .accessibilityHint(reason ?? hint)
    }
}

/// An action as a caller names it: the words on its button and what it does (a neighbouring phrase, a notice's «Вернуть»).
struct PolkaAction {
    let title: String
    let perform: () -> Void
}

/// One option of a choice (segments, a drop-down list): its value and its words, and what VoiceOver says of it where
/// that is more than the words (the speed's «70» is «70 %», canvas R-05).
struct PolkaOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    var spoken: String?
    var id: Value { value }
}
