import SwiftUI

// The theme the kit «Полка» draws in. Every control stands on paper, the light shelf included (kit rules, «Лист на
// пюпитре»): what decides a colour by state is here once, so the components never pick a colour of their own.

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

/// A plain control's press (an icon button: close, ±, a neighbour): `surface-2` while pressed (kit rules, «Общие правила
/// состояний»), `nodata` when it cannot act, its focus ring.
struct PolkaPressStyle: ButtonStyle {
    var cornerRadius = PolkaRadius.sm

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            configuration.label
                .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
                .background(state.pressed ? PolkaColor.surface2 : Color.clear, in: RoundedRectangle(cornerRadius: cornerRadius))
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
