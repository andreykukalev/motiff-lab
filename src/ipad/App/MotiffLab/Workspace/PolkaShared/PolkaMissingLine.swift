import SwiftUI

/// What is missing, said where it is missing (brief 7.1 rule 19; kit rules, «Работа музыканта как опора»; canvas O-08):
/// two to four words in `lacking`, `text-muted`, after the `nodata` sign, and right under them the action that gives
/// it, where the screen has one. The one look of «missing» on every screen: no count, no promise, no advice, and never
/// a banner. Not here: what is missing and what gives it, which are the caller's.
struct PolkaMissingLine: View {
    let words: String
    /// The way to give what is missing; nil where the screen has none.
    var action: PolkaAction?
    /// What VoiceOver is told the action does.
    var hint = ""

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            HStack(spacing: PolkaMeasure.lackingGap) {
                PolkaIcon(.nodata, size: PolkaMeasure.lackingSign).foregroundStyle(PolkaColor.nodata).accessibilityHidden(true)
                Text(words).polkaText(PolkaType.lacking).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let action {
                Button(action.title, action: action.perform)
                    .buttonStyle(.polka(.normal, place: .panel))
                    .accessibilityHint(hint)
                    .help(hint.isEmpty ? action.title : hint)
            }
        }
    }
}
