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
    /// It stands in the tones of a window (PolkaWindowTones.swift).
    var window = false

    /// The fill of a pressed control that has none of its own: `surface-2`, which is a window's own tone, so `track` there.
    var pressFill: Color { window ? PolkaColor.track : PolkaColor.surface2 }
}

/// A button style's body that reads the enabled and focus states from the environment once and hands them, with the
/// press, to `draw`; the gallery draws a state by calling a style's look with a state of its own.
struct PolkaStateReader<Content: View>: View {
    let pressed: Bool
    let draw: (PolkaControlState) -> Content
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused
    @Environment(\.polkaWindowTones) private var window

    init(pressed: Bool, @ViewBuilder draw: @escaping (PolkaControlState) -> Content) {
        self.pressed = pressed
        self.draw = draw
    }

    var body: some View {
        draw(PolkaControlState(pressed: pressed, enabled: enabled, focused: focused, window: window))
    }
}

/// A plain control's press (an icon button: close, ±, a neighbour): `surface-2`, `track` in a window, while pressed (kit
/// rules, «Общие правила состояний»), or `fill` on a ground of that colour, `nodata` when it cannot act, its focus ring.
struct PolkaPressStyle: PolkaPressable {
    var cornerRadius = PolkaRadius.sm
    var fill: Color?

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
            .background(state.pressed ? fill ?? state.pressFill : Color.clear, in: RoundedRectangle(cornerRadius: cornerRadius))
            .polkaFocusRing(state.focused, cornerRadius: cornerRadius)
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

extension View {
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

    /// The same for a control whose reason nothing beside it says: a touch tells it (`why`, its words and what shows them).
    func polkaUnavailable(telling why: PolkaAction?) -> some View {
        polkaUnavailable(why?.title).polkaTells(why)
    }

    /// A touch of this unavailable control tells why.
    func polkaTells(_ why: PolkaAction?) -> some View {
        overlay {
            if let why {
                Color.clear.contentShape(Rectangle()).onTapGesture(perform: why.perform).accessibilityHidden(true)
            }
        }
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
    /// A second line under the title, where the control has one (PolkaPresets).
    var detail: String?
    /// Why it cannot be chosen now, told when it is touched (PolkaSegments); nil while it can.
    var waits: PolkaAction?
    var id: Value { value }
}
