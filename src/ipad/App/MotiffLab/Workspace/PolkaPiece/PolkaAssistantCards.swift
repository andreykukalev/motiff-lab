import SwiftUI

/// A question (canvas B-24, NT-13): amber, in a conversation at the right, and `wide`, a ready one over its answer. What it was about is
/// said by VoiceOver alone.
struct PolkaAssistantQuestion: View {
    let exchange: AssistantExchange
    var wide = false
    let text: UIText

    var body: some View {
        let about = PolkaPieceAssistant.about(exchange, text)
        Text(exchange.question).polkaText(PolkaType.body.medium).foregroundStyle(PolkaColor.ink)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: wide ? .infinity : nil, alignment: .leading)
            .padding(.horizontal, PolkaAssistantMeasure.inset)
            .padding(.vertical, PolkaSpace.md)
            .background(PolkaColor.on, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
            .padding(.leading, wide ? 0 : PolkaAssistantMeasure.questionLeft)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(about.isEmpty ? exchange.question : text.format("polkaPiece.assistant.question.spoken", exchange.question, about))
            .accessibilityAddTraits(.isHeader)
    }
}

/// What the assistant or the app says (behavior.md, part 9: «белая карточка: ответ»). Every answer, a line of what was done and what
/// stands in the way are drawn on it, with no other sign.
struct PolkaAssistantCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PolkaAssistantMeasure.inset)
            .polkaRaised()
    }
}

/// Words of a card of the conversation, a note's sign among them in the music face.
struct PolkaAssistantLine: View {
    let words: String
    var style = PolkaType.body
    var colour = PolkaColor.ink

    var body: some View {
        Text(PolkaTempoMark.line(words, style)).polkaText(style).foregroundStyle(colour)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// An answer on its way (canvas B-24l): three dots; where the question is, `words` tell VoiceOver alone.
struct PolkaAssistantWaiting: View {
    let words: String

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            ForEach(Self.dots, id: \.self) { shade in
                Circle().fill(PolkaColor.edge.opacity(shade)).frame(width: PolkaAssistantMeasure.dot, height: PolkaAssistantMeasure.dot)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(words)
        .accessibilityAddTraits(.updatesFrequently)
    }

    /// How dark each of them is, the first the darkest.
    private static let dots = [1, PolkaAssistantMeasure.dotSecond, PolkaAssistantMeasure.dotThird]
}

/// What stands between the question and its answer (brief 4.14.6; canvas B-24k, B-24d): why, with the way to sign in or the consent.
/// The question waits in the field, whose own button sends it again. No network and no Pro are the line over the field
/// (PolkaAssistantFootLine), not a card (`of`).
struct PolkaAssistantObstacle: View {
    let note: String
    @ObservedObject var consent: AssistantConsent
    let text: UIText
    let signIn: () -> Void

    /// What the card says of how the assistant stands; nil where the line over the field does.
    static func of(standing: String?) -> String? {
        standing == RelayProblem.offline.note || standing == RelayProblem.pro.note ? nil : standing
    }

    var body: some View {
        let recovery = AssistantRecovery.of(note)
        if recovery == .consent, let list = consent.list {
            AssistantConsentCard(list: list, text: text)
        } else {
            PolkaAssistantCard {
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    PolkaAssistantLine(words: text[note], style: PolkaType.answerLead)
                    if recovery == .signIn {
                        Button(action: signIn) { Text(text["polkaSettings.account.signIn"]).frame(maxWidth: .infinity) }.buttonStyle(.polka(.main))
                    }
                }
            }
        }
    }
}
