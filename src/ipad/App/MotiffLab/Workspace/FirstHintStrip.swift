import SwiftUI

/// The first hint shown now on Für Elise (`FirstHints`), in the top strip under the bar as a draft's pill stands: the page
/// gives it its room and nothing lies on the notes (CLAUDE.md, «Пюпитр»), so it points in words, never a bubble over the
/// page. Its ✕ closes it for good; doing what a hint says closes that one too, shown or not: the music starting (a tap
/// places the playhead, Play plays from there), a selection made, Insights opened. VoiceOver reads its words as one
/// element with the ✕ beside it and hears each next hint as it comes. Nothing of it in concert mode, which has no strips,
/// in «Фокус» or on a view shown over the piece (the screen leaves it out there, `topStrip`). Since v1.14 it also shows the
/// draft's one hint under the draft's row (`order` [.place], `DraftAssemblyPill`), ended once a place's card opens.
struct FirstHintStrip: View {
    @ObservedObject var hints: FirstHints
    /// The hints this strip shows, one at a time in this order: Für Elise's three, or the draft's one.
    var order = FirstHint.onExample
    /// What each hint asks for, as the screen sees it now.
    let playing: Bool
    let selected: Bool
    let insightsOpen: Bool
    /// A place's card open at its label (v1.14), what the draft's hint asks for.
    var placeOpened = false
    let text: UIText

    var body: some View {
        if let hint = hints.current(in: order) {
            // E-first-8, E-first-9: what a hint says, done, ends that hint, shown or not; the first ends as the music starts.
            row(hint)
                .onChange(of: playing, initial: true) { _, on in if on { hints.finish(.play) } }
                .onChange(of: selected, initial: true) { _, on in if on { hints.finish(.select) } }
                .onChange(of: insightsOpen, initial: true) { _, on in if on { hints.finish(.insights) } }
                .onChange(of: placeOpened, initial: true) { _, on in if on { hints.finish(.place) } }
                // E-first-7: the next hint is heard as it comes; the first is read where it stands, under the bar.
                .onChange(of: hints.current(in: order)) { _, next in
                    if let next { AccessibilityNotification.Announcement(next.words(text)).post() }
                }
        }
    }

    private func row(_ hint: FirstHint) -> some View {
        HintStripRow(icon: hint.icon, closeLabel: text["hints.close"], closeId: "ml-first-hint-close", close: { hints.finish(hint) }) {
            // E-first-11: every hint's words stand here, only the one shown seen and read, so the strip keeps one height
            // while any hint is left: the page is not laid out again as the first gives way to the second when the music
            // starts. The others are `hidden()`: they keep their room but are out of the accessibility tree, so neither
            // VoiceOver nor the walk finds a hint that is not shown.
            ZStack(alignment: .leading) {
                ForEach(order, id: \.self) { each in
                    if each == hint { words(each) } else { words(each).hidden() }
                }
            }
        }
    }

    /// A hint's step and words, read as one element.
    private func words(_ hint: FirstHint) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            // «Подсказка 1 из 3» only where the strip has more than one to show.
            if order.count > 1 {
                Text(text.format("hints.step", String(step(hint)), String(order.count)))
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
            }
            Text(hint.words(text))
                .dsType(.label)
                .foregroundStyle(Color.ds("ink"))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ml-first-hint-\(hint.rawValue)")
    }

    /// The hint's place in `order`, from 1.
    private func step(_ hint: FirstHint) -> Int {
        (order.firstIndex(of: hint) ?? 0) + 1
    }
}

/// A row of the hint strip under the bar (the first hints, v1.12; «Знакомство», v1.15 `PieceIntroStrip`): the icon in
/// cobalt, what it says, and its ✕, on the accent's tint, a fingertip's ✕ at its right.
struct HintStripRow<Content: View>: View {
    let icon: String
    let closeLabel: String
    let closeId: String
    let close: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .center, spacing: CGFloat.ds("s-3")) {
            Icon(name: icon, size: CGFloat.ds("icon-l"))
                .foregroundStyle(Color.ds("accent"))
            content
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: close) {
                Icon(name: "close")
                    .foregroundStyle(Color.ds("ink-2"))
                    .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(closeLabel)
            .accessibilityIdentifier(closeId)
        }
        .padding(.leading, CGFloat.ds("s-3"))
        .padding(.vertical, CGFloat.ds("s-2"))
        .background(Color.ds("accent-tint"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .frame(maxWidth: .infinity)
    }
}
