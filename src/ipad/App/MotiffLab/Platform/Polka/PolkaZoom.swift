import SwiftUI

/// How much is in view, as the musician reads it: the number and its word in the number's plural form («2», «такта»).
struct PolkaZoomAmount: Equatable {
    let number: String
    let word: String

    init(number: String, word: String) {
        self.number = number
        self.word = word
    }

    /// `value` with the words `key.one`, `.few` and `.many`; a part («7,4 октавы») takes the form of a few, in English of many.
    init(_ value: Double, key: String, _ text: UIText) {
        let whole = value == value.rounded()
        number = value.formatted(.number.precision(.fractionLength(0...1)).locale(text.locale))
        let part = text.language == "ru" ? "few" : "many"
        word = text["\(key).\(whole ? UIText.pluralForm(text.language, Int(value)) : part)"]
    }
}

/// The scale of a view that says how much it shows (kit rules, «Падающие ноты», the row over the lanes; canvas IN-05 to
/// IN-08): «− 2 такта +», where − shows less, and so larger, and + shows more. It knows no more than what to say and
/// whether there is less or more to show; the numbers stay with who draws the view (the falling notes' `fall-zoom.ts`).
struct PolkaZoomCount: View {
    let amount: PolkaZoomAmount
    /// What it counts, for VoiceOver («Сколько тактов видно»).
    let name: String
    let fewer: PolkaAction
    let more: PolkaAction
    var canLessen = true
    var canAdd = true
    /// What a touch of the number opens under it; nil: the number is only read.
    var opens: PolkaZoomMenu?
    @State private var open = false

    var body: some View {
        HStack(spacing: 0) {
            step(.minus, fewer, enabled: canLessen)
            if let opens { number(opening: opens) } else { number.accessibilityHidden(true) }
            step(.plus, more, enabled: canAdd)
        }
        .padding(PolkaSpace.xxs)
        .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }

    private var number: some View {
        HStack(spacing: PolkaSpace.xs) {
            HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.xs) {
                Text(amount.number).polkaText(PolkaType.tempo.sized(PolkaLaneMeasure.countNumber)).monospacedDigit()
                Text(amount.word).polkaText(PolkaType.tempoShare)
            }
            if opens != nil { PolkaIcon(.down, size: PolkaLaneMeasure.countArrow).foregroundStyle(PolkaColor.textMuted) }
        }
        .foregroundStyle(PolkaColor.ink)
        .fixedSize()
        // One width whatever the word, so that the buttons do not move under the finger.
        .frame(minWidth: PolkaLaneMeasure.countWidth, minHeight: PolkaSize.touchMin)
    }

    /// The number as the button of its menu, in `band` with an `edge` frame while that is open (canvas IN-07).
    private func number(opening menu: PolkaZoomMenu) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.sm)
        return Button { open.toggle() } label: { number }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm, fill: PolkaColor.line))
            .background { if open { shape.fill(PolkaColor.band) } }
            .overlay { if open { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.selectedBorder) } }
            .help(menu.name)
            .accessibilityLabel(menu.name)
            .accessibilityValue("\(amount.number) \(amount.word)")
            .polkaPopover(isPresented: $open) { PolkaZoomMenuList(menu: menu) }
    }

    private func step(_ icon: PolkaIconName, _ action: PolkaAction, enabled: Bool) -> some View {
        Button(action: action.perform) {
            PolkaIcon(icon).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm, fill: PolkaColor.line))
        .background { if enabled { PolkaZoomPlate(cornerRadius: PolkaRadius.sm) } }
        .disabled(!enabled)
        .help(action.title)
        .accessibilityLabel(action.title)
        .accessibilityValue("\(amount.number) \(amount.word)")
    }
}

/// What the number of a scale opens: its name for VoiceOver and its rows.
struct PolkaZoomMenu {
    struct Row: Identifiable {
        let id: String
        let icon: PolkaIconName
        let title: String
        /// False, and it is pale: there is nowhere farther to go.
        let enabled: Bool
        let action: () -> Void
    }

    let name: String
    let rows: [Row]
}

/// The rows under the number; they stay open for a step more, till a touch beside them.
private struct PolkaZoomMenuList: View {
    let menu: PolkaZoomMenu

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(menu.rows) { row in
                if row.id != menu.rows.first?.id { PolkaRule(colour: PolkaColor.hair) }
                Button(action: row.action) {
                    HStack(spacing: PolkaSpace.md) {
                        PolkaIcon(row.icon)
                        Text(row.title).polkaText(PolkaType.label).multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(row.enabled ? PolkaColor.ink : PolkaColor.nodata)
                    .padding(.horizontal, PolkaSpace.sm)
                    .frame(maxWidth: .infinity, minHeight: PolkaLaneMeasure.menuRow, alignment: .leading)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
                .disabled(!row.enabled)
                .accessibilityIdentifier(row.id)
            }
        }
        .frame(width: PolkaLaneMeasure.menuWidth)
    }
}

/// «Авто»: the best view, chosen by the app, in `band` with an `edge` frame while it is shown (kit rules, «Падающие ноты»).
/// Any change of the musician's switches it off, a touch of it brings it back.
struct PolkaAutoButton: View {
    let title: String
    /// What it does, for VoiceOver («Подобрать лучший вид»).
    let hint: String
    let isOn: Bool
    /// Its icon alone, in half the screen (canvas IN-51).
    var iconOnly = false
    let turnOn: () -> Void

    var body: some View {
        Button(action: turnOn) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.fit)
                if !iconOnly { Text(title).polkaText(PolkaType.label) }
            }
            .padding(.horizontal, iconOnly ? 0 : PolkaSpace.md)
            .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md, fill: PolkaColor.line))
        .modifier(PolkaZoomChoice(isOn: isOn))
        .fixedSize()
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }
}

/// The eye with the letter «А»: the notes' names on the lanes, shown in `band` with an `edge` frame, hidden crossed out.
struct PolkaNamesButton: View {
    let title: String
    let isOn: Bool
    let half: Bool
    let turn: () -> Void

    var body: some View {
        Button(action: turn) {
            PolkaIcon(isOn ? .namesOn : .namesOff, size: PolkaLaneMeasure.namesIcon)
                .foregroundStyle(isOn ? PolkaColor.ink : PolkaColor.textMuted)
                .frame(width: half ? PolkaLaneMeasure.namesHalfWidth : PolkaLaneMeasure.namesWidth, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md, fill: PolkaColor.line))
        .modifier(PolkaZoomChoice(isOn: isOn))
        .help(title)
        .accessibilityLabel(title)
    }
}

/// What is on in the row over the lanes stands in `band` with an `edge` frame, what is off on the white plate.
private struct PolkaZoomChoice: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        content
            .background { if isOn { shape.fill(PolkaColor.band) } else { PolkaZoomPlate(cornerRadius: PolkaRadius.md) } }
            .overlay { if isOn { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.selectedBorder) } }
            .polkaSelected(isOn)
    }
}

/// The white plate under a button of the scale that is not on.
private struct PolkaZoomPlate: View {
    let cornerRadius: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius).fill(PolkaColor.paper).polkaShadow(PolkaShadow.pill)
    }
}
