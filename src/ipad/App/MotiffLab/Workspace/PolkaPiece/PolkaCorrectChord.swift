import SwiftUI

/// The way to the sheet of a chord of the chosen place (brief 4.7.17): «Поправить аккорд», or «Назвать аккорды самому» where the app names too few.
/// It opens the sheet of `bar` where its words name one; else of several bars the musician chooses one, each with the chord that stands there; the only one opens at once.
struct PolkaCorrectChord: View {
    @ObservedObject var chords: PolkaChordRound
    let title: String
    /// The bar its words name; nil where they name none.
    var bar: Int?
    /// Under other rows of a card: a rule parts it from them.
    var ruled = false
    let text: UIText
    /// Opens the sheet of the bar of this number.
    let correct: (Int) -> Void
    @State private var choosing = false

    /// The pickup has no number to open by; nothing is named where nothing sounds.
    private var bars: [ChordRoundAnswer.Bar] { chords.bars.filter { $0.bar > 0 && $0.state != .silent } }

    /// The one bar a touch opens at once; nil where the musician chooses.
    nonisolated static func opens(_ bars: [ChordRoundAnswer.Bar], named: Int?) -> Int? { named ?? (bars.count == 1 ? bars.first?.bar : nil) }

    /// The first bar whose chord has no name.
    nonisolated static func unnamed(_ bars: [ChordRoundAnswer.Bar]) -> Int? { bars.first { $0.state == .unnamed && $0.bar > 0 }?.bar }

    var body: some View {
        if !bars.isEmpty {
            if ruled { PolkaRule() }
            PolkaAssistantActionButton(title: title, icon: .pencil, chevron: true) {
                if let only = Self.opens(bars, named: bar) { correct(only) } else { choosing = true }
            }
            .polkaMenu(isPresented: $choosing) {
                PolkaList(options: bars.map(option), selection: nil) { bar in
                    choosing = false
                    correct(bar)
                }
            }
            .accessibilityIdentifier("ml-correct-chord")
        }
    }

    private func option(_ bar: ChordRoundAnswer.Bar) -> PolkaListOption<Int> {
        PolkaListOption(value: bar.bar, title: "\(BarSpan(bar.bar, bar.bar).text) \(PolkaChordCell.words(bar, text))",
                        spoken: "\(barsText(bar.bar, bar.bar, text)), \(PolkaChordRound.spoken(bar, text))")
    }
}
