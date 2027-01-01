import SwiftUI

/// The shelf's button back to the place left (kit rules, «Кнопка возврата (NE-06, NE-27)»): «Назад к / тактам 4–8» on two lines, white as the
/// shelf's other buttons and of one size whatever it says: longer bars are drawn smaller. VoiceOver has it in full (`title`).
struct PolkaShelfBackButton: View {
    /// Its words on their two lines.
    let words: String
    let title: String
    var unavailable: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(words).polkaText(PolkaType.labelSm)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(PolkaBar.leastScale)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .padding(.horizontal, PolkaSpace.xs)
        }
        .buttonStyle(PolkaShelfIconStyle(selected: false, size: CGSize(width: PolkaSize.backButton, height: PolkaSize.reach), plate: true))
        .polkaUnavailable(unavailable)
        .help(title)
        .accessibilityLabel(title)
    }
}
