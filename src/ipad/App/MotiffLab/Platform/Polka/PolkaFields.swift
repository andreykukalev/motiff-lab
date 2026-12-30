import SwiftUI

// The one field of the windows and panels (instruction of 29 December, part 4, «Поле»; canvas B-119): its name over it at the
// left, where its value comes from at the right, one value and one sign in it. The search field is PolkaField.swift's.

/// The line round a field: quiet round a value that stands, `control-border` round a field that opens empty to be written in
/// and round every field while «Increase Contrast» is on, `ink` while it is typed in, `danger` when what it holds was refused.
enum PolkaFieldEdge: Equatable {
    case value, empty, focused, refused

    init(focused: Bool, refused: Bool, opensEmpty: Bool, contrast: ColorSchemeContrast) {
        self = refused ? .refused : focused ? .focused : opensEmpty || contrast == .increased ? .empty : .value
    }

    var colour: Color {
        switch self {
        case .value: PolkaColor.line
        case .empty: PolkaColor.controlBorder
        case .focused: PolkaColor.ink
        case .refused: PolkaColor.danger
        }
    }

    var width: CGFloat {
        switch self {
        case .value, .empty: PolkaSize.lineWidth
        case .focused: PolkaMeasure.selectedBorder
        case .refused: PolkaFormMeasure.refusedLine
        }
    }
}

/// A field in its size, which no state changes: in a window its white, its shadow and its line (`PolkaFieldEdge`); beside the notes,
/// whose fields the instruction of 29 December left as they were, `paper` in a `control-border` frame.
private struct PolkaFieldLook: ViewModifier {
    let focused: Bool
    let refused: Bool
    let opensEmpty: Bool
    let height: CGFloat?
    let radius: CGFloat
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.polkaWindowTones) private var window

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        let edge = PolkaFieldEdge(focused: focused, refused: refused, opensEmpty: opensEmpty || !window, contrast: contrast)
        content
            .frame(minHeight: height ?? (window ? PolkaSize.field : PolkaSize.touchMin))
            .background {
                if window {
                    shape.fill(PolkaColor.raised).polkaShadow(PolkaShadow.field)
                } else {
                    shape.fill(PolkaColor.paper)
                }
            }
            .overlay {
                shape.strokeBorder(edge.colour, lineWidth: window ? edge.width : PolkaMeasure.controlBorderWidth).allowsHitTesting(false)
            }
            .contentShape(shape)
    }
}

extension View {
    /// A field to write in, at least `size.field` high (`size.touch-min` beside the notes) or the `height` its board gives.
    /// `opensEmpty`: it is empty when its window opens; its line stays as it was while it is written in.
    func polkaField(focused: Bool, refused: Bool = false, opensEmpty: Bool = false, height: CGFloat? = nil,
                    radius: CGFloat = PolkaRadius.md) -> some View {
        modifier(PolkaFieldLook(focused: focused, refused: refused, opensEmpty: opensEmpty, height: height, radius: radius))
            .polkaListTouch(nil)
    }

    /// A button that looks as a field with a value to choose; its touch stays the button's.
    func polkaFieldFace() -> some View {
        modifier(PolkaFieldLook(focused: false, refused: false, opensEmpty: false, height: nil, radius: PolkaRadius.md))
    }
}

/// A field under its name (canvas B-119, B-61, AC-04): the name, at the end where the value comes from or what is done with it
/// (`beside`: «Вернуть из файла»), and the field, `lead` from its start. The words over it are hidden from VoiceOver, for the
/// field itself says them, in one phrase (`spoken`).
struct PolkaLabelledField<Beside: View, Field: View>: View {
    let label: String
    var source: String?
    let focused: Bool
    var refused = false
    var opensEmpty = false
    var height = PolkaSize.field
    var lead = PolkaFormMeasure.inset
    @ViewBuilder let beside: Beside
    @ViewBuilder let field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaFormMeasure.captionGap) {
            // Side by side, or one under the other where a longer language or a larger text needs it: neither is cut.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                    name
                    Spacer(minLength: 0)
                    end
                }
                VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                    name
                    end
                }
            }
            .padding(.horizontal, PolkaSpace.xxs)
            field
                .polkaText(polkaFieldValue)
                .foregroundStyle(PolkaColor.ink)
                .padding(.leading, lead)
                .polkaField(focused: focused, refused: refused, opensEmpty: opensEmpty, height: height)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var name: some View {
        polkaFieldName(label).accessibilityHidden(true)
    }

    @ViewBuilder private var end: some View {
        if let source {
            Text(source).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted).accessibilityHidden(true)
        }
        beside
    }
}

extension PolkaLabelledField where Beside == EmptyView {
    init(label: String, source: String? = nil, focused: Bool, refused: Bool = false, opensEmpty: Bool = false,
         height: CGFloat = PolkaSize.field, lead: CGFloat = PolkaFormMeasure.inset, @ViewBuilder field: () -> Field) {
        self.init(label: label, source: source, focused: focused, refused: refused, opensEmpty: opensEmpty, height: height,
                  lead: lead, beside: { EmptyView() }, field: field)
    }
}

@MainActor private func polkaFieldName(_ name: String) -> some View {
    Text(name).polkaText(PolkaType.caption.medium).foregroundStyle(PolkaColor.text2)
}

extension View {
    /// Under a name in the look of a field's (B-61: «Плейлисты»; B-152: «Куда»): what is no single field to write in, but is
    /// read beside those that are.
    func polkaFieldNamed(_ name: String) -> some View {
        VStack(alignment: .leading, spacing: PolkaFormMeasure.captionGap) {
            polkaFieldName(name).padding(.horizontal, PolkaSpace.xxs).accessibilityAddTraits(.isHeader)
            self
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What VoiceOver says after a field's name: its value and where that comes from («3/8, из нот пьесы»).
func polkaFieldSpoken(_ value: String, source: String?) -> String {
    [value, source ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
}

/// The one value in a field, written, chosen or counted; «Не знаю» looks like any other.
private var polkaFieldValue: PolkaTextStyle { PolkaType.label.sized(PolkaFormMeasure.value) }

/// A field whose value is chosen from a list: one arrow down, and the system's menu with the chosen one ticked.
struct PolkaListField<Value: Hashable>: View {
    let label: String
    var source: String?
    let options: [PolkaOption<Value>]
    @Binding var selection: Value

    var body: some View {
        let value = options.first { $0.value == selection }?.title ?? ""
        PolkaLabelledField(label: label, source: source, focused: false, lead: 0) {
            Menu {
                Picker(label, selection: $selection) {
                    ForEach(options) { option in Text(option.title).tag(option.value) }
                }
            } label: {
                HStack(spacing: PolkaSpace.sm) {
                    Text(value).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    PolkaIcon(.down, size: PolkaMeasure.iconSmall)
                }
                .foregroundStyle(PolkaColor.ink)
                .padding(.horizontal, PolkaFormMeasure.inset)
                .padding(.vertical, PolkaSpace.xs)
                .frame(minHeight: PolkaSize.field)
                .contentShape(Rectangle())
            }
            .menuIndicator(.hidden)
            .tint(PolkaColor.ink)
            .accessibilityLabel(label)
            .accessibilityValue(polkaFieldSpoken(value, source: source))
        }
    }
}

/// What is typed in a field of a number.
enum PolkaTypedNumber: Equatable {
    case unknown, number(Int), outside

    init(_ typed: String, in range: ClosedRange<Int>) {
        if typed.isEmpty {
            self = .unknown
        } else {
            self = Int(typed).flatMap { range.contains($0) ? .number($0) : nil } ?? .outside
        }
    }

    /// The digits of what was typed or pasted, no more of them than the range's largest number has.
    static func digits(_ typed: String, in range: ClosedRange<Int>) -> String {
        String(typed.filter { $0.isASCII && $0.isNumber }.prefix(String(range.upperBound).count))
    }
}

/// A field of a whole number: «123» at its end and the keyboard's digits. Empty, it says `unknown` as a value; a number
/// outside the range is refused with `outside` under the field once the typing ends. The caller reads what is typed by
/// `PolkaTypedNumber`.
struct PolkaNumberField: View {
    let label: String
    var source: String?
    @Binding var typed: String
    let range: ClosedRange<Int>
    let unknown: String
    let outside: String
    @FocusState private var focused: Bool

    var body: some View {
        let refused = !focused && PolkaTypedNumber(typed, in: range) == .outside
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaLabelledField(label: label, source: source, focused: focused, refused: refused) {
                HStack(spacing: PolkaSpace.sm) {
                    TextField(label, text: $typed, prompt: Text(unknown).foregroundStyle(PolkaColor.ink))
                        .keyboardType(.numberPad)
                        .focused($focused)
                        .submitLabel(.done)
                        .accessibilityLabel(label)
                        .accessibilityValue(focused ? typed : polkaFieldSpoken(typed.isEmpty ? unknown : typed, source: source))
                    Text(verbatim: "123").polkaText(PolkaType.sourceTag).foregroundStyle(PolkaColor.textMuted).accessibilityHidden(true)
                }
                .padding(.trailing, PolkaFormMeasure.inset)
            }
            .onTapGesture { focused = true }
            if refused { PolkaProblemLine(line: outside) }
        }
        .onChange(of: typed) { _, now in
            let digits = PolkaTypedNumber.digits(now, in: range)
            if digits != now { typed = digits }
        }
    }
}

/// Fields two in a row, each half of the room; one under another when any of them has words wider than that, so that a name,
/// where a value comes from and the value are never cut.
struct PolkaFieldColumns: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let room = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? Self.room(for: subviews.map(ideal))
        let rows = self.rows(subviews, room: room)
        return CGSize(width: room, height: rows.map(\.height).reduce(0, +) + PolkaSpace.lg * CGFloat(max(rows.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var top = bounds.minY
        for row in self.rows(subviews, room: bounds.width) {
            for (place, index) in row.fields.enumerated() {
                let left = bounds.minX + CGFloat(place) * (row.width + PolkaFormMeasure.columnGap)
                subviews[index].place(at: CGPoint(x: left, y: top), proposal: ProposedViewSize(width: row.width, height: nil))
            }
            top += row.height + PolkaSpace.lg
        }
    }

    /// Whether fields of these widths of their own stand two in a row in `room`.
    static func pairs(_ own: [CGFloat], room: CGFloat) -> Bool {
        room >= Self.room(for: own)
    }

    private static func room(for own: [CGFloat]) -> CGFloat {
        (own.max() ?? 0) * 2 + PolkaFormMeasure.columnGap
    }

    private func ideal(_ subview: LayoutSubview) -> CGFloat {
        subview.sizeThatFits(.unspecified).width
    }

    private func rows(_ subviews: Subviews, room: CGFloat) -> [(fields: [Int], width: CGFloat, height: CGFloat)] {
        let pairs = Self.pairs(subviews.map(ideal), room: room)
        let width = pairs ? (room - PolkaFormMeasure.columnGap) / 2 : room
        return stride(from: 0, to: subviews.count, by: pairs ? 2 : 1).map { first in
            let fields = Array(first..<min(first + (pairs ? 2 : 1), subviews.count))
            let heights = fields.map { subviews[$0].sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
            return (fields, width, heights.max() ?? 0)
        }
    }
}

/// What did not work, in `danger` with its sign (canvas AC-08), said aloud as it comes.
struct PolkaProblemLine: View {
    let line: String
    /// Not said by VoiceOver as it comes: a line hidden, there only for its height.
    var silent = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            PolkaIcon(.info, size: PolkaMeasure.iconSmall)
            Text(line).polkaText(PolkaType.caption).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(PolkaColor.danger)
        .accessibilityElement(children: .combine)
        .onAppear { if !silent { UIAccessibility.post(notification: .announcement, argument: line) } }
    }
}
