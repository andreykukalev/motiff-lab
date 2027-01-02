import SwiftUI

/// The one line over the question's field (behavior.md, part 9: «над полем не больше одной строки, и только в «Разговоре»»): what
/// stands in it now, by how the assistant stands.
enum PolkaAssistantFootLine: Equatable {
    /// «Нет сети · Проверить» (B-15).
    case offline
    /// «Свои вопросы входят в Pro · Подробнее», said nowhere else.
    case pro

    /// Before signing in and the consent, whose card says itself what to do, there is none.
    static func of(standing: String?, hasPro: Bool?) -> Self? {
        if standing == RelayProblem.pro.note { return .pro }
        if AssistantRecovery.isGate(standing) { return nil }
        if standing == RelayProblem.offline.note { return .offline }
        return hasPro == false ? .pro : nil
    }
}

/// The line as it is drawn: 44 high, its words and the way it offers, one button.
struct PolkaAssistantFootLineView: View {
    let line: PolkaAssistantFootLine
    let text: UIText
    /// The network is being asked for.
    let checking: Bool
    let press: () -> Void

    var body: some View {
        Button(action: press) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) { said; Spacer(minLength: 0); act }
                VStack(alignment: .leading, spacing: PolkaSpace.xs) { said; act }
            }
            .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
        }
        .buttonStyle(PolkaPressStyle())
        .disabled(checking)
        .accessibilityIdentifier("ml-assistant-line")
    }

    private var said: some View {
        HStack(spacing: PolkaSpace.sm) {
            if line == .offline { PolkaIcon(.wifioff, size: PolkaMeasure.iconMedium).accessibilityHidden(true) }
            Text(text[line == .offline ? RelayProblem.offline.note : "polkaPiece.assistant.pro"]).polkaText(PolkaType.label.medium)
                .multilineTextAlignment(.leading)
        }
        .foregroundStyle(PolkaColor.text2)
    }

    private var act: some View {
        Text(text[line == .offline ? "polkaPiece.assistant.offline.check" : "polkaPiece.assistant.pro.more"]).polkaText(PolkaType.label)
            .foregroundStyle(checking ? PolkaColor.nodata : PolkaColor.ink).fixedSize()
    }
}
