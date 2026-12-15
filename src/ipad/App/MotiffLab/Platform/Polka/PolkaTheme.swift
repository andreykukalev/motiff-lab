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
/// shelf is brass with a bar, on paper an ink frame on `surface-selected`; the focus ring is `app` on light surfaces
/// and `dark.focus` on dark ones («Итоги проверки 15 декабря»).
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
    /// A pressed control inside a raised group, which already has the plain pressed fill on the shelf.
    var pressedRaised: Color { self == .paper ? PolkaColor.surface2 : PolkaColor.ledge3 }
    /// The chosen segment's fill and its text (kit: on the shelf `on-ledge` with `ledge` text; canvas B-96, B-102: on
    /// paper `ink` with `paper` text).
    var chosenFill: Color { self == .paper ? PolkaColor.ink : PolkaColor.onLedge }
    var chosenInk: Color { self == .paper ? PolkaColor.paper : PolkaColor.ledge }
    /// The keyboard's focus ring.
    var focus: Color { self == .paper ? PolkaColor.app : Self.darkFocus }

    private static let darkFocus = Color(polka: PolkaPalette.darkFocus)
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
                .polkaFocusRing(state.focused, cornerRadius: cornerRadius, on: surface)
        }
    }
}

extension View {
    /// The keyboard's focus ring (kit rules, «Общие правила состояний», предложено): 3 pt with a 2 pt gap round the
    /// control, in place of the system's halo.
    func polkaFocusRing(_ focused: Bool, cornerRadius: CGFloat, on surface: PolkaSurface) -> some View {
        let outset = PolkaMeasure.focusGap + PolkaMeasure.focusRing / 2
        return overlay {
            if focused {
                RoundedRectangle(cornerRadius: cornerRadius + outset)
                    .stroke(surface.focus, lineWidth: PolkaMeasure.focusRing)
                    .padding(-outset)
            }
        }
        .focusEffectDisabled()
    }

    /// The trait VoiceOver reads for a chosen item (kit rules: «передаётся признаком selected, не только цветом»).
    func polkaSelected(_ selected: Bool) -> some View {
        accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// A control that cannot act says why, beside it or in its hint (kit rules, «Недоступное»): off while `reason` is
    /// given, which VoiceOver reads as the hint.
    func polkaUnavailable(_ reason: String?) -> some View {
        disabled(reason != nil)
            .accessibilityHint(reason ?? "")
    }
}

/// An action as a caller names it: the words on its button and what it does (a neighbouring phrase, a notice's «Вернуть»).
struct PolkaAction {
    let title: String
    let perform: () -> Void
}

/// One option of a choice (segments, a drop-down list): its value and its words.
struct PolkaOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    var id: Value { value }
}
