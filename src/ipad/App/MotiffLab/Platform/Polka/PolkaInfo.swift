import SwiftUI

// A footnote folded into an (i) (kit rules, «Весь холст в виде «Лист на пюпитре»», 21.12: «сноски свёрнуты в (i),
// текст по касанию и для VoiceOver»): the button and the words it shows, for a notice, a panel's row, heading or place
// row. Where the words stand and what VoiceOver reads them with is the caller's: neither part is VoiceOver's own, so
// the caller gives the footnote to what it explains, as its label's end or its hint.

/// The (i): a touch shows or hides the footnote (`shown` is the caller's), a pointer's hover names it. Where a board
/// draws the footnote's own sign in its place (the lock of the takes kept on this iPad, O-03), that `icon`.
struct PolkaInfoButton: View {
    let detail: String
    @Binding var shown: Bool
    var icon = PolkaIconName.info

    var body: some View {
        Button { shown.toggle() } label: {
            PolkaIcon(icon).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
        .help(detail)
        .accessibilityHidden(true)
    }
}

/// The footnote's words, shown while its (i) is on: `caption`, `text-muted`, as many lines as they take.
struct PolkaInfoText: View {
    let detail: String

    var body: some View {
        Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
    }
}

/// The footnote's words in a popover, a notice's: as wide as they are on one line, then on as many lines as they take in
/// the width of the kit's popover over the shelf (T-01) and the popover's room. A popover offers its content no width, so the words are given one.
struct PolkaNoticeDetail: View {
    let detail: String
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        AtMost(widest: min(PolkaMeasure.labelPopoverWidth, room ?? .infinity)) { PolkaInfoText(detail: detail) }
    }

    /// Its one view at its own width, `widest` at most.
    private struct AtMost: Layout {
        let widest: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let words = subviews.first else { return .zero }
            return words.sizeThatFits(ProposedViewSize(width: min(words.sizeThatFits(.unspecified).width, widest), height: nil))
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}
