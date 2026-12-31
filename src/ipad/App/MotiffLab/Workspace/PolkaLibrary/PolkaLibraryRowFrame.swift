import SwiftUI

/// Where a row stands on its sheet: the first and the last round the sheet's corners, all but the last have the line under
/// them.
struct PolkaLibraryRowPlace: Equatable {
    var first = false
    var last = false
}

/// A row's frame: `size.library-row` high at least, on the white sheet of its group, a line under it from the title's edge
/// to the sheet's; the piece opened last on `band`, a ticked one on `surface-selected`, the one under the finger on
/// `surface-2`. The row's button holds `content`; `side` («⋯», «Добавить») stands beside it, a button of its own, so
/// VoiceOver reads the row as a group of the two (kit rules, «Доступность»), and `foot` under both. The stack's sign (`sign`) leads
/// the row, a button of its own too, and the title starts where its zone ends. A piece of the app's own is a row of the same
/// frame (PolkaLibraryStarters).
struct PolkaLibraryRowFrame<Content: View, Side: View, Foot: View>: View {
    let place: PolkaLibraryRowPlace
    var chosen: Bool?
    var open = false
    var height = PolkaSize.libraryRow
    var sign: PolkaStackSign?
    /// The button's name for VoiceOver («Название, композитор») and its description.
    let spoken: String
    var described = ""
    var hint = ""
    let act: () -> Void
    @ViewBuilder let content: () -> Content
    @ViewBuilder let side: () -> Side
    @ViewBuilder let foot: () -> Foot
    @State private var pressed = false

    var body: some View {
        let top = place.first ? PolkaRadius.lg : 0
        let bottom = place.last ? PolkaRadius.lg : 0
        let shape = UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom, topTrailingRadius: top)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                sign
                button
                side().padding(.trailing, PolkaSpace.xxs)
            }
            // The sign is as high as the row its words make.
            .fixedSize(horizontal: false, vertical: true)
            foot()
        }
        .background(tint, in: shape)
        .background(PolkaColor.paper, in: shape)
        .overlay(alignment: .bottom) { if !place.last { PolkaRule().padding(.leading, sign == nil ? PolkaSpace.lg : PolkaSize.stackSign) } }
        .accessibilityElement(children: .contain)
    }

    private var button: some View {
        Button(action: act) {
            HStack(spacing: PolkaSpace.sm) {
                if let chosen { PolkaLibraryCheck(on: chosen) }
                content()
            }
            .padding(.vertical, PolkaSpace.xs)
            .padding(.leading, sign == nil ? PolkaSpace.lg : 0)
            .frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
            // As high as its words are: offered less, a stack cuts the second line of the title.
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaLibraryRowPress(pressed: $pressed))
        .accessibilityLabel(spoken)
        .accessibilityValue(described)
        .accessibilityHint(hint)
        .accessibilityAddTraits(chosen == true ? [.isButton, .isSelected] : .isButton)
    }

    private var tint: Color {
        if pressed { return PolkaColor.surface2 }
        if chosen == true { return PolkaColor.surfaceSelected }
        return open ? PolkaColor.band : Color.clear
    }
}

/// The row's button: its press drawn by the frame under the whole row (`pressed`), its focus ring.
struct PolkaLibraryRowPress: PolkaPressable {
    @Binding var pressed: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .foregroundStyle(PolkaColor.ink)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.xs)
            .onChange(of: state.pressed) { _, now in pressed = now }
    }
}
