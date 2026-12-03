import SwiftUI

/// The trials under Insights' «Гитара» (UX «Гитара в приложении», «Инсайты»: «Кнопки-пробы»; v1.9 и-4): «Без каподастра»
/// while the version uses a capo, «Ниже по грифу» while its fingering is «Удобная»; a tap shows the version so on the page
/// and it sounds so, «Как было» puts the choice back. Both are Pro, as in «Инструмент»: without it a tap is refused and
/// the line says why, as the menu says it. Offered on the piece's own guitar view, not on a guitar draft's.
struct GuitarTrialsRow: View {
    let score: ScoreController
    @ObservedObject var guitar: GuitarViewModel
    let text: UIText
    @EnvironmentObject private var account: Account

    var body: some View {
        let trials = GuitarTrial.offered(capo: guitar.shown?.capo.fret ?? 0, guitar.allowed)
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            FlowLayout(spacing: CGFloat.ds("s-2")) {
                if guitar.tried != nil {
                    Button(text["guitar.trial.back"]) { score.takeGuitarTrialBack() }
                        .buttonStyle(DSChipStyle(on: true))
                }
                ForEach(trials, id: \.self) { trial in
                    Button(text["guitar.trial.\(trial.rawValue)"]) { score.tryGuitar(trial) }
                        .buttonStyle(DSChipStyle())
                        .accessibilityHint(text["guitar.trial.hint"])
                }
                if !guitar.pro && !trials.isEmpty { ProTag() }
            }
            if guitar.proAsked {
                Text(text[account.player == nil ? "guitar.signInPrompt" : "guitar.proPrompt"])
                    .dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["guitar.trials"])
    }
}
