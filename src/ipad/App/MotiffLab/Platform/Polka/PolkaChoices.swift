import SwiftUI
import UIKit

/// A switch (kit rules: the system's UISwitch; canvas B-65, B-96): its title in `label` with a caption under it, in a
/// row at least 48 high. On, off and unavailable, saying why. VoiceOver reads the switch, named by the title, its hint the
/// reason it cannot act or else the caption.
struct PolkaToggle: View {
    let title: String
    var detail: String?
    @Binding var isOn: Bool
    var unavailable: String?
    /// In a panel its switch stands in a frame (`polkaSwitchFrame`).
    var framed = false

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaTitleAndDetail(title: title, detail: detail, enabled: unavailable == nil)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            PolkaSwitch(isOn: $isOn, name: title, hint: unavailable ?? detail)
                .fixedSize()
                .polkaSwitchFrame(framed)
        }
        .frame(minHeight: PolkaSize.control)
        .disabled(unavailable != nil)
    }
}

/// The system's switch, its motion, haptics and VoiceOver its own, in the kit's colours (kit rules, «Нажатие и
/// включение»): on, the track `state.toggle-on` and the thumb `state.toggle-thumb` (in the dark theme a brass track with a
/// dark thumb, a light thumb on `dark.ink` not showing); off, the system's. SwiftUI's Toggle cannot colour the thumb.
struct PolkaSwitch: UIViewRepresentable {
    @Binding var isOn: Bool
    let name: String
    let hint: String?

    private static let track = UIColor.polka(PolkaPalette.stateToggleOn)
    private static let thumb = UIColor.polka(PolkaPalette.stateToggleThumb)

    func makeCoordinator() -> Coordinator {
        Coordinator(isOn: $isOn)
    }

    func makeUIView(context: Context) -> UISwitch {
        let view = UISwitch()
        view.onTintColor = Self.track
        view.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        return view
    }

    func updateUIView(_ view: UISwitch, context: Context) {
        let coordinator = context.coordinator
        coordinator.isOn = $isOn
        // A touch turns the switch first and tells of it after (`changed`): an update that comes in between, for
        // anything else on the screen, finds the binding at its old value and must not turn the switch back (the walk's
        // touch of «Полстраницы вперёд» moved it and left it as it was, runs 50052373296 and 50058577721). So only a
        // value of the binding the switch has not been given yet is given to it.
        if coordinator.takes(isOn) {
            if view.isOn != isOn { view.setOn(isOn, animated: !context.transaction.disablesAnimations) }
            Self.paintThumb(view)
        }
        let enabled = context.environment.isEnabled
        if view.isEnabled != enabled { view.isEnabled = enabled }
        view.accessibilityLabel = name
        view.accessibilityHint = hint
    }

    /// The switch's whole size as it draws itself, which it keeps whatever it is given: its intrinsic size alone leaves
    /// out its alignment insets, a strip at its end that the frame round it (`polkaSwitchFrame`) then left outside.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UISwitch, context: Context) -> CGSize? {
        let whole = uiView.frame(forAlignmentRect: CGRect(origin: .zero, size: uiView.intrinsicContentSize)).size
        return CGSize(width: max(whole.width, uiView.bounds.width), height: max(whole.height, uiView.bounds.height))
    }

    /// The thumb takes the kit's colour while the switch is on, the system's while it is off.
    static func paintThumb(_ view: UISwitch) {
        view.thumbTintColor = view.isOn ? thumb : nil
    }

    @MainActor final class Coordinator: NSObject {
        var isOn: Binding<Bool>
        /// The binding's value the switch was last given; nil before the first, and once the musician has turned the
        /// switch, whose next update gives it the binding's value again (a change the binding's owner did not take).
        private var given: Bool?

        init(isOn: Binding<Bool>) {
            self.isOn = isOn
        }

        /// Whether the switch is given `value` of the binding now: when it differs from the one given last. Records it.
        func takes(_ value: Bool) -> Bool {
            guard given != value else { return false }
            given = value
            return true
        }

        /// The musician turned it: the binding takes the switch's state, the thumb its colour at once.
        @objc func changed(_ sender: UISwitch) {
            PolkaSwitch.paintThumb(sender)
            given = nil
            isOn.wrappedValue = sender.isOn
        }
    }
}

extension View {
    /// The `control-border` frame round a switch in a panel's row (kit rules, «Лист на пюпитре»: «переключатели с
    /// рамкой control-border»; canvas PS-04, B-44), so the switch reads as one while it is off on paper.
    func polkaSwitchFrame(_ framed: Bool = true) -> some View {
        overlay {
            Capsule().strokeBorder(framed ? PolkaColor.controlBorder : Color.clear, lineWidth: PolkaMeasure.controlBorderWidth)
                .allowsHitTesting(false)
        }
    }
}

/// A row's title in `label` and its caption in `caption` under it, `nodata` both when the row cannot act.
struct PolkaTitleAndDetail: View {
    let title: String
    let detail: String?
    var enabled = true

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(title).polkaText(PolkaType.label).foregroundStyle(enabled ? PolkaColor.ink : PolkaColor.nodata)
            if let detail {
                Text(detail).polkaText(PolkaType.caption).foregroundStyle(enabled ? PolkaColor.textMuted : PolkaColor.nodata)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

/// A choice row (kit rules, «Компоненты и состояния»): 48 or more high, a circle on the left, a caption under the
/// title. Chosen, it has the kit's selected look on paper (an `ink` frame of 2 on `surface-selected`) and its circle a
/// dot, so the choice shows by shape as well as colour, and VoiceOver reads it as selected. A row that cannot be chosen
/// (`polkaUnavailable` round it) has its words in `nodata` and its circle in `hair` (kit rules, «Недоступное»). Not
/// `framed`, it leaves its fill and frame to the card it stands in with what it holds besides (`polkaChoiceCard`).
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

/// The row's circle, the icon's large size: a `control-border` ring, `hair` while the row cannot be chosen, or an `ink`
/// ring with an `ink` dot when chosen.
struct PolkaChoiceMark: View {
    let chosen: Bool
    var enabled = true

    var body: some View {
        ZStack {
            Circle().strokeBorder(chosen ? PolkaColor.ink : enabled ? PolkaColor.controlBorder : PolkaColor.hair,
                                  lineWidth: chosen ? PolkaMeasure.selectedBorder : PolkaMeasure.controlBorderWidth)
            if chosen {
                Circle().fill(PolkaColor.ink).padding(PolkaMeasure.selectedBorder + PolkaSpace.xs)
            }
        }
        .frame(width: PolkaMeasure.iconLarge, height: PolkaMeasure.iconLarge)
        .accessibilityHidden(true)
    }
}

/// The choice row's fill and frame in each state.
struct PolkaChoiceRowStyle: ButtonStyle {
    let chosen: Bool
    /// Not framed, only a press fills the row: the card round it has the fill and the frame (`polkaChoiceCard`).
    var framed = true

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(chosen: chosen, framed: framed, state: state) { configuration.label }
        }
    }

    static func look<Label: View>(chosen: Bool, framed: Bool = true, state: PolkaControlState,
                                  @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return label()
            .frame(minHeight: PolkaSize.control)
            .background(state.pressed && !chosen ? PolkaColor.surface2 : Color.clear, in: shape)
            .polkaChoiceCard(chosen: chosen, framed: framed)
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}

extension View {
    /// A choice row's fill and frame: `paper`, or `surface-selected` in an `ink` frame of 2 while chosen. Round a
    /// row and what it holds besides under its words, as one card (canvas B-149: the piece a recording goes to), the row
    /// inside not `framed`, which draws neither.
    func polkaChoiceCard(chosen: Bool, framed: Bool = true) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return background(framed ? (chosen ? PolkaColor.surfaceSelected : PolkaColor.paper) : Color.clear, in: shape)
            .overlay { shape.strokeBorder(framed && chosen ? PolkaColor.ink : Color.clear, lineWidth: PolkaMeasure.selectedBorder) }
    }
}

/// A drop-down list (kit rules, «Компоненты и состояния»; canvas B-57, B-59): 48 high in a `control-border` frame, its
/// caption over the value, which stands large; open, the system's menu lists the options with the chosen one ticked.
/// `marked` shows a choice that narrows what is listed (a filter set) with the kit's selected look on paper. With
/// `fitsAll` the closed list is as wide as its widest option, so a short list of fixed words is never cut and does not
/// change its width with the choice; a list of the musician's own words (composers, tags) takes the room it is given.
struct PolkaDropdown<Value: Hashable>: View {
    let caption: String
    let options: [PolkaOption<Value>]
    @Binding var selection: Value
    var marked = false
    var fitsAll = false
    /// Four side by side in the speed's popover (B-65): less room round the words, which are never cut nor broken
    /// (E-ramp-10).
    var tight = false

    var body: some View {
        Menu {
            Picker(caption, selection: $selection) {
                ForEach(options) { option in
                    Text(option.title).tag(option.value)
                }
            }
        } label: {
            PolkaDropdownFace(caption: caption, value: title, marked: marked, widest: fitsAll ? options.map(\.title) : [],
                              tight: tight)
        }
        .menuIndicator(.hidden)
        .tint(PolkaColor.ink)
        .accessibilityLabel(caption)
        .accessibilityValue(title)
    }

    private var title: String {
        options.first { $0.value == selection }?.title ?? ""
    }
}

/// A row of a panel with a drop-down list (canvas PD-12): its name, and at its end the value that stands, which a touch
/// anywhere in the row changes in the system's menu.
struct PolkaMenuRow<Value: Hashable>: View {
    let name: String
    let options: [PolkaOption<Value>]
    @Binding var selection: Value

    var body: some View {
        let value = options.first { $0.value == selection }?.title ?? ""
        Menu {
            Picker(name, selection: $selection) {
                ForEach(options) { option in Text(option.title).tag(option.value) }
            }
        } label: {
            HStack(spacing: PolkaSpace.sm) {
                Text(name).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2)
                Spacer(minLength: 0)
                Text(value).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).multilineTextAlignment(.trailing)
                PolkaIcon(.updown, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted)
            }
            .frame(minHeight: PolkaSize.control)
            .contentShape(Rectangle())
        }
        .menuIndicator(.hidden)
        .tint(PolkaColor.ink)
        .accessibilityLabel(name)
        .accessibilityValue(value)
    }
}

/// What the closed list shows.
struct PolkaDropdownFace: View {
    let caption: String
    let value: String
    let marked: Bool
    /// The values the face makes room for, whichever shows (`PolkaDropdown.fitsAll`).
    var widest: [String] = []
    var tight = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        HStack(spacing: tight ? PolkaSpace.xs : PolkaSpace.sm) {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(caption).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
                ZStack(alignment: .leading) {
                    ForEach(widest, id: \.self) { other in
                        Text(other).polkaText(PolkaType.label).lineLimit(1).hidden().accessibilityHidden(true)
                    }
                    Text(value).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).lineLimit(1)
                }
            }
            .fixedSize(horizontal: tight, vertical: false)
            .frame(maxWidth: .infinity, alignment: .leading)
            PolkaIcon(.updown, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
        }
        .padding(.horizontal, tight ? PolkaSpace.sm : PolkaSpace.md)
        .padding(.vertical, PolkaSpace.xs)
        .frame(minHeight: PolkaSize.control)
        .background(marked ? PolkaColor.surfaceSelected : PolkaColor.paper, in: shape)
        .overlay {
            shape.strokeBorder(marked ? PolkaColor.ink : PolkaColor.controlBorder,
                               lineWidth: marked ? PolkaMeasure.selectedBorder : PolkaMeasure.controlBorderWidth)
        }
        .contentShape(shape)
    }
}
