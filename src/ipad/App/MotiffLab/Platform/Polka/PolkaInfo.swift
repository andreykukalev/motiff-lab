import SwiftUI

// A footnote folded into an (i) (kit rules, «Весь холст в виде «Лист на пюпитре»», 21.12: «сноски свёрнуты в (i),
// текст по касанию и для VoiceOver»): the button and the words it shows, for a notice, a panel's row, heading or place
// row. Where the words stand and what VoiceOver reads them with is the caller's: neither part is VoiceOver's own, so
// the caller gives the footnote to what it explains, as its label's end or its hint.

/// The (i): a touch shows or hides the footnote (`shown` is the caller's), a pointer's hover names it.
struct PolkaInfoButton: View {
    let detail: String
    @Binding var shown: Bool

    var body: some View {
        Button { shown.toggle() } label: {
            PolkaIcon(.info).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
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
