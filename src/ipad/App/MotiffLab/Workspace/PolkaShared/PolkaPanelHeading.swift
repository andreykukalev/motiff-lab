import SwiftUI

/// A section's name before a rule in a panel (B-41: «Услышать», «Увидеть», «Считать», «Разобрать»; B-44: «Что
/// щёлкает», «Отпустить метроном»; B-49: «Что звучит»).
struct PolkaPanelHeading: View {
    let title: String
    /// The title for VoiceOver where it writes bars in numerals; nil: the title.
    var spoken: String?
    /// How many stand under it (B-48), after the rule.
    var count: Int?

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(title).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted).fixedSize()
                .accessibilityLabel(spoken ?? title)
                .accessibilityAddTraits(.isHeader)
            PolkaRule()
            if let count {
                Text(String(count)).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
            }
        }
    }
}
