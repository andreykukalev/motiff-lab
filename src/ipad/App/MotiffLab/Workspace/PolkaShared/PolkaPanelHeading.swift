import SwiftUI

/// A section's name before a rule in a panel (B-41: «Услышать», «Увидеть», «Считать», «Разобрать»; B-44: «Что
/// щёлкает», «Отпустить метроном»; B-49: «Что звучит»).
struct PolkaPanelHeading: View {
    let title: String

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(title).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted).fixedSize()
                .accessibilityAddTraits(.isHeader)
            PolkaRule()
        }
    }
}
