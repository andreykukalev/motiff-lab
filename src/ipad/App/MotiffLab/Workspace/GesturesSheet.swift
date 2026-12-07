import SwiftUI

/// «Жесты» from «Ещё» (v1.12 plan item 5, the lead's decision 2): every gesture of the notes in one list, each its name and
/// what it does, as the approved behaviour says it (`docs/ux-baseline.md`: PLAY-05, SEL-02, PHR-01, PHR-02, SEL-04,
/// PLAY-02, VIEW-12, INK-01, VIEW-17, VIEW-18; Цикл held for «Постепенно ускорять», v1.13, E-ramp-9), and «Показать
/// подсказки снова», which brings the three first hints back on Für Elise (`FirstHints`). It only tells; nothing here changes how a gesture works.
struct GesturesSheet: View {
    @ObservedObject var hints: FirstHints
    let text: UIText
    @Environment(\.dismiss) private var dismiss

    /// The gestures in the order a player meets them: the three of the hints first.
    static let gestures: [(name: String, line: String)] = [
        ("gestures.tap", "gestures.tapLine"),
        ("gestures.select", "gestures.selectLine"),
        ("gestures.insights", "gestures.insightsLine"),
        ("gestures.phrase", "gestures.phraseLine"),
        ("gestures.handles", "gestures.handlesLine"),
        ("gestures.playhead", "gestures.playheadLine"),
        ("gestures.loop", "gestures.loopLine"),
        ("gestures.turn", "gestures.turnLine"),
        ("gestures.pen", "gestures.penLine"),
        ("gestures.concert", "gestures.concertLine"),
        ("gestures.keys", "gestures.keysLine"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-5")) {
                HStack {
                    Text(text["gestures.title"])
                        .dsType(.title)
                        .foregroundStyle(Color.ds("ink"))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    SheetCloseButton(text: text)
                }
                ForEach(Self.gestures, id: \.name) { gesture in
                    VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                        Text(text[gesture.name])
                            .dsType(.bodyStrong)
                            .foregroundStyle(Color.ds("ink"))
                        Text(text[gesture.line])
                            .dsType(.body)
                            .foregroundStyle(Color.ds("ink-2"))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                Rectangle().fill(Color.ds("hairline")).frame(height: 1)
                VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                    // E-first-6: with no hint gone there is nothing to bring back; the button says so by being dim.
                    Button(text["gestures.showHints"]) {
                        hints.showAgain()
                        dismiss()
                    }
                    .buttonStyle(DSButtonStyle(kind: .secondary))
                    .disabled(hints.done.isEmpty)
                    .accessibilityIdentifier("ml-gestures-show-hints")
                    Text(text["gestures.showHintsLine"])
                        .dsType(.caption)
                        .foregroundStyle(Color.ds("ink-2"))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(CGFloat.ds("s-6"))
        }
        .background(Color.ds("surface").ignoresSafeArea())
    }
}
