import SwiftUI

/// A choice of two or three (ds.css `.seg`): the chosen one on the accent's strong tint. Each option keeps the width of
/// its word in the chosen weight, so the control does not change size when the choice moves (#479 item 11).
struct SegmentedChoice<Value: Hashable>: View {
    let options: [(Value, String)]
    let chosen: Value
    let label: String
    /// Where the walk presses an option by its value rather than its word: each option is `<identifier>-<value>`
    /// («ml-instrument-guitar»); nil for none.
    var identifier: String? = nil
    let choose: (Value) -> Void
    /// Dimmed where its choice does nothing now, as the kit's other controls (`DSItemStyle`).
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                let value = options[index].0
                let name = options[index].1
                let on = value == chosen
                Button {
                    choose(value)
                } label: {
                    // The word in the chosen weight holds the option's width either way.
                    SteadyWord(text: name, on: on)
                        .foregroundStyle(on ? Color.ds("ink") : Color.ds("ink-2"))
                        .modifier(SegmentFill(on: on))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier(identifier.map { "\($0)-\(value)" } ?? "")
            }
        }
        .modifier(SegmentedCapsule())
        .opacity(isEnabled ? 1 : 0.38)
        .accessibilityLabel(label)
    }
}

/// An option of a segmented choice (ds.css `.seg button`): the chosen one on the accent's strong tint. Where a fingertip is
/// asked (`itemReach`, the top bar since v1.11), the option's touch takes the whole reach while its tint keeps the capsule's
/// inner height (SegmentedCapsule).
struct SegmentFill: ViewModifier {
    let on: Bool
    @Environment(\.itemReach) private var reach

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, CGFloat.ds("s-3"))
            .frame(maxHeight: .infinity)
            .background {
                Capsule().fill(on ? Color.ds("accent-tint-strong") : .clear)
                    .frame(maxHeight: reach > 0 ? SegmentedCapsule.inner : .infinity)
            }
            .contentShape(reach > 0 ? AnyShape(Rectangle()) : AnyShape(Capsule()))
    }
}

/// The capsule a segmented choice sits in (ds.css `.seg`), at the width of its options, `h-compact` high. Where a fingertip
/// is asked (`itemReach`) the options stand the reach high round it, so each takes a whole fingertip (spec §3.2: targets of
/// at least 44 pt) and the capsule looks as it always did.
struct SegmentedCapsule: ViewModifier {
    /// The room between the capsule's edge and the chosen option's tint.
    static let inset: CGFloat = 2
    /// The chosen option's tint's height inside the capsule.
    static var inner: CGFloat { CGFloat.ds("h-compact") - 2 * inset }
    @Environment(\.itemReach) private var reach

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, Self.inset)
            .padding(.vertical, reach > 0 ? 0 : Self.inset)
            .frame(height: max(reach, CGFloat.ds("h-compact")))
            .background {
                Capsule().fill(Color.ds("surface"))
                    .overlay(Capsule().strokeBorder(Color.ds("hairline")))
                    .frame(height: CGFloat.ds("h-compact"))
            }
            .fixedSize()
            .accessibilityElement(children: .contain)
    }
}
