import SwiftUI

/// The way to the sheet of a chord of the chosen place (brief 4.7.17): «Поправить аккорд», or «Назвать аккорды самому» where the app names too few.
/// Of several bars the musician chooses one, each with the chord that stands there; the only one opens at once.
struct PolkaCorrectChord: View {
    @ObservedObject var chords: PolkaChordRound
    let title: String
    let text: UIText
    /// Opens the sheet of the bar of this number.
    let correct: (Int) -> Void
    @State private var choosing = false

    /// The pickup has no number to open by; nothing is named where nothing sounds.
    private var bars: [ChordRoundAnswer.Bar] { chords.bars.filter { $0.bar > 0 && $0.state != .silent } }

    var body: some View {
        if let first = bars.first {
            PolkaAssistantActionButton(title: title, icon: .pencil, chevron: true) {
                if bars.count == 1 { correct(first.bar) } else { choosing = true }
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
