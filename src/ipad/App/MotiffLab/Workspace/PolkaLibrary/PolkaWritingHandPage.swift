import SwiftUI

/// «Рука» of «Настройки» (behavior.md, 4.11.9: «Рука определяется по наклону стилуса, поменять: «Настройки», «Рука»»; its place in
/// the list: canvas B-134): which hand writes.
struct PolkaWritingHandPage: View {
    let text: UIText
    @AppStorage(WritingHand.key) private var chosen = WritingHand.byLean.rawValue

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PolkaTitleAndDetail(title: text["polkaSettings.hand.writes"], detail: text["polkaSettings.hand.writes.detail"])
                .fixedSize(horizontal: false, vertical: true)
                .polkaSettingsCell()
            ForEach(WritingHand.allCases, id: \.self) { hand in
                PolkaRule()
                PolkaChoiceRow(title: text["polkaSettings.hand.\(hand.rawValue)"], chosen: chosen == hand.rawValue, action: { hand.choose() }, framed: false)
                    .accessibilityIdentifier("ml-settings-hand-\(hand.rawValue)")
            }
        }
        .polkaRaised(cornerRadius: PolkaRadius.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("ml-settings-hand")
    }
}
