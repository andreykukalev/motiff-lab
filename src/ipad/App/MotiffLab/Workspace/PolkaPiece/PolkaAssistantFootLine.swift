import SwiftUI

/// The one line over the question's field (instruction of 29 December, part 5: «над полем не больше одной строки»): what stands in
/// it now, by how the assistant stands.
enum PolkaAssistantFootLine: Equatable {
    /// «Нет сети · Проверить» (B-15).
    case offline
    /// «Свои вопросы входят в Pro · Подробнее» (B-04), said nowhere else.
    case pro
    /// «Готовые вопросы», from the conversation to them, and the way back.
    case ready, conversation

    /// `begun`: a conversation is open, `choosing`: the ready questions show in its place, `offers`: there are some. Before a
    /// gate, which says itself what to do, and over the list of conversations there is none.
    static func of(standing: String?, hasPro: Bool?, listing: Bool, begun: Bool, choosing: Bool, offers: Bool) -> Self? {
        if listing || AssistantRecovery.isGate(standing) { return nil }
        if begun, choosing { return .conversation }
        if standing == RelayProblem.offline.note { return .offline }
        if begun, offers { return .ready }
        return hasPro == false ? .pro : nil
    }
}

/// The line as it is drawn: 44 high, its words and the way it offers.
struct PolkaAssistantFootLineView: View {
    let line: PolkaAssistantFootLine
    let text: UIText
    /// The network is being asked for.
    let checking: Bool
    let press: () -> Void

    var body: some View {
        switch line {
        case .offline: said(RelayProblem.offline.note, "polkaPiece.assistant.offline.check").disabled(checking)
        case .pro: said("polkaPiece.assistant.pro", "polkaPiece.assistant.pro.more")
        case .ready: way("polkaPiece.assistant.ready", .questions, PolkaAssistantMeasure.questionsIcon)
        case .conversation: way("polkaPiece.assistant.toChat", .left, PolkaMeasure.iconSmall)
        }
    }

    /// Words and what can be done about them, one button.
    private func said(_ words: String, _ way: String) -> some View {
        Button(action: press) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) { said(words); Spacer(minLength: 0); act(way) }
                VStack(alignment: .leading, spacing: PolkaSpace.xs) { said(words); act(way) }
            }
            .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
        }
        .buttonStyle(PolkaPressStyle())
        .accessibilityIdentifier("ml-assistant-line")
    }

    private func said(_ words: String) -> some View {
        Text(text[words]).polkaText(PolkaType.label.medium).foregroundStyle(PolkaColor.textMuted).multilineTextAlignment(.leading)
    }

    private func act(_ words: String) -> some View {
        Text(text[words]).polkaText(PolkaType.label).foregroundStyle(checking ? PolkaColor.nodata : PolkaColor.ink).underline().fixedSize()
    }

    private func way(_ words: String, _ sign: PolkaIconName, _ size: CGFloat) -> some View {
        Button(action: press) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(sign, size: size)
                Text(text[words]).polkaText(PolkaType.label).lineLimit(1)
            }
            .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle())
        .accessibilityIdentifier("ml-assistant-line")
    }
}
