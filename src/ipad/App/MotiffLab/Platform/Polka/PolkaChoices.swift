import SwiftUI

/// A switch (kit rules, «Переключатель»; canvas EV-01, B-98): its title in `label` with a caption under it, in a
/// row at least 48 high. On, off and unavailable, saying why. VoiceOver reads the switch, named by the title, its hint the
/// reason it cannot act or else the caption.
struct PolkaToggle: View {
    /// The sign at its start («Держать PDF на этом iPad», canvas SP-04, B-100).
    var icon: PolkaIconName?
    let title: String
    var detail: String?
    @Binding var isOn: Bool
    var unavailable: String?

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            if let icon { PolkaIcon(icon).foregroundStyle(unavailable == nil ? PolkaColor.text2 : PolkaColor.nodata) }
            PolkaTitleAndDetail(title: title, detail: detail, enabled: unavailable == nil)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            PolkaSwitch(isOn: $isOn, name: title, hint: unavailable ?? detail)
        }
        .frame(minHeight: PolkaSize.control)
        .disabled(unavailable != nil)
    }
}

/// The switch alone: a track of `size.toggle`, `state.toggle-on` or `state.toggle-off`, and a white thumb 3 from its edge, which the system's
/// UISwitch cannot be coloured to while it is off. A touch, its haptics and its place in a list or a bar are a button's of the kit; for
/// VoiceOver and the keyboard it is the system's switch.
struct PolkaSwitch: View {
    @Binding var isOn: Bool
    let name: String
    let hint: String?
    /// How often the musician has turned it: the haptics are for their touch alone.
    @State private var turns = 0

    var body: some View {
        Button {
            turns += 1
            isOn.toggle()
        } label: {
            Color.clear.frame(width: PolkaSize.toggle.width, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaSwitchStyle(isOn: isOn))
        .sensoryFeedback(.impact(weight: .light), trigger: turns)
        .accessibilityRepresentation { Toggle(name, isOn: $isOn).accessibilityHint(hint ?? "") }
    }
}

private struct PolkaSwitchStyle: PolkaPressable {
    let isOn: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .background {
                Capsule().fill(!state.enabled ? PolkaColor.line : isOn ? PolkaColor.stateToggleOn : PolkaColor.stateToggleOff)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        Circle().fill(PolkaColor.stateToggleThumb).polkaShadow(PolkaShadow.raised).padding(PolkaFormMeasure.trackInset)
                    }
                    .frame(height: PolkaSize.toggle.height)
                    .animation(.easeOut(duration: PolkaMotion.popover), value: isOn)
                    .polkaFocusRing(state.focused, cornerRadius: PolkaSize.toggle.height / 2)
            }
    }
}

/// A row's title in `label` and its caption in `caption` under it, `nodata` both when the row cannot act.
struct PolkaTitleAndDetail: View {
    let title: String
    let detail: String?
    /// The detail is the musician's own words, a label's name, in their hand.
    var byHand = false
    var enabled = true
    /// It takes something away (PolkaMenuItem): its title in `danger`.
    var danger = false
    /// The detail as it is shown where a sign in it has a face of its own (a note's).
    var marked: AttributedString?

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(title).polkaText(PolkaType.label).foregroundStyle(!enabled ? PolkaColor.nodata : danger ? PolkaColor.danger : PolkaColor.ink)
            if let detail {
                Text(marked ?? AttributedString(detail)).polkaText(byHand ? PolkaType.handMark.sized(PolkaMeasure.labelChipText) : PolkaType.caption)
                    .foregroundStyle(!enabled ? PolkaColor.nodata : byHand ? PolkaColor.pencil : PolkaColor.textMuted)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

/// A choice row (kit rules, «Компоненты и состояния»): 48 or more high, a circle on the left, a caption under the
/// title, white as whatever is pressed. Chosen, it lies on `on` and its circle has a
/// dot, so the choice shows by shape as well as colour, and VoiceOver reads it as selected. A row that cannot be chosen
/// (`polkaUnavailable` round it) has its words in `nodata` and its circle in `line` (kit rules, «Недоступное»). Not
/// `framed`, it is a row of a white sheet with no corners of its own, chosen filled as any row.
struct PolkaChoiceRow: View {
    let title: String
    var detail: String?
    let chosen: Bool
    let action: () -> Void
    var framed = true
    @Environment(\.isEnabled) private var enabled

    /// Where its words start, past its circle: what its card holds besides stands under them.
    static let wordsInset = PolkaSpace.md + PolkaMeasure.iconLarge + PolkaSpace.md

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.md) {
                PolkaChoiceMark(chosen: chosen, enabled: enabled)
                PolkaTitleAndDetail(title: title, detail: detail, enabled: enabled)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
        }
        .buttonStyle(PolkaChoiceRowStyle(chosen: chosen, framed: framed))
        .polkaSelected(chosen)
    }
}

/// The row's circle, the icon's large size: a `control-border` ring, `line` while the row cannot be chosen, or an `ink`
/// ring with an `ink` dot when chosen.
struct PolkaChoiceMark: View {
    let chosen: Bool
    var enabled = true
    /// Chosen: `ink`, or `app` for what the draft's try changes (canvas B-30).
    var colour = PolkaColor.ink

    var body: some View {
        ZStack {
            Circle().strokeBorder(chosen ? colour : enabled ? PolkaColor.controlBorder : PolkaColor.line,
                                  lineWidth: chosen ? PolkaMeasure.selectedBorder : PolkaMeasure.controlBorderWidth)
            if chosen {
                Circle().fill(colour).padding(PolkaMeasure.selectedBorder + PolkaSpace.xs)
            }
        }
        .frame(width: PolkaMeasure.iconLarge, height: PolkaMeasure.iconLarge)
        .accessibilityHidden(true)
    }
}

/// The choice row's fill and frame in each state.
struct PolkaChoiceRowStyle: PolkaPressable {
    let chosen: Bool
    /// Not framed, a row of a sheet or a card that cuts its corners (`polkaRaised`, `polkaChoiceCard`).
    var framed = true

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        Self.look(chosen: chosen, framed: framed, state: state) { label }
    }

    static func look<Label: View>(chosen: Bool, framed: Bool = true, state: PolkaControlState,
                                  @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: framed ? PolkaRadius.md : 0)
        return label()
            .frame(minHeight: PolkaSize.control)
            .polkaFace(on: chosen, pressed: state.pressed && !chosen, quiet: !framed, in: shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}

extension View {
    /// Round a row and what it holds besides under its words, as one card (canvas B-149: the piece a recording goes to), the row
    /// inside not `framed`, which has no ground of its own.
    func polkaChoiceCard(chosen: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return clipShape(shape).polkaFace(on: chosen, in: shape)
    }
}

/// A row of a panel with a drop-down list (the library's filters): its name, and at its end the value that stands, which a touch
/// anywhere in the row changes in a list under it (`polkaMenu`).
struct PolkaMenuRow<Value: Hashable>: View {
    let name: String
    let options: [PolkaOption<Value>]
    @Binding var selection: Value
    @State private var open = false

    var body: some View {
        let value = options.first { $0.value == selection }?.title ?? ""
        Button { open = true } label: {
            HStack(spacing: PolkaSpace.sm) {
                Text(name).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2)
                Spacer(minLength: 0)
                Text(value).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).multilineTextAlignment(.trailing)
                PolkaIcon(.down, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted)
            }
            .frame(minHeight: PolkaSize.control)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .accessibilityLabel(name)
        .accessibilityValue(value)
        .polkaMenu(isPresented: $open) { PolkaMenuChoices(options: options, selection: $selection, open: $open) }
    }
}
