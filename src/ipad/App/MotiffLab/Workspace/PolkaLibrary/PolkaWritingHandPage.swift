import SwiftUI

/// «Рука» of «Настройки» (behavior.md, 4.11.9: «Рука определяется по наклону стилуса, поменять: «Настройки», «Рука»»; its place in
/// the list: canvas B-134): which hand writes.
struct PolkaWritingHandPage: View {
    let text: UIText
    @AppStorage(WritingHand.key) private var chosen = WritingHand.byLean.rawValue

    var body: some View {
        PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaTitleAndDetail(title: text["polkaSettings.hand.writes"], detail: text["polkaSettings.hand.writes.detail"])
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(WritingHand.allCases, id: \.self) { hand in
                    PolkaChoiceRow(title: text["polkaSettings.hand.\(hand.rawValue)"], chosen: chosen == hand.rawValue) { hand.choose() }
                        .accessibilityIdentifier("ml-settings-hand-\(hand.rawValue)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("ml-settings-hand")
    }
}
