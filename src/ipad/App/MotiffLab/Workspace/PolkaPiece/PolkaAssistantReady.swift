import SwiftUI

/// «Готовые вопросы» (canvas B-04, NT-16): what the app answers itself about the place or the piece, free and with nothing sent.
/// Amber, as the question it becomes. Nothing to answer: nothing of it.
struct PolkaAssistantReady: View {
    @ObservedObject var ready: AssistantReadyQuestions
    /// Another question is on its way.
    let busy: Bool
    let text: UIText
    /// The question of this id is asked.
    let ask: (String) -> Void

    var body: some View {
        if !ready.listed.isEmpty {
            VStack(alignment: .leading, spacing: PolkaAssistantMeasure.gap) {
                Text(text["polkaPiece.assistant.ready"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                ForEach(ready.listed) { ready in
                    Button { ask(ready.id) } label: { face(ready.question) }
                        .buttonStyle(PolkaAssistantReadyStyle())
                        .polkaUnavailable(busy ? text["polkaPiece.assistant.send.busy"] : nil, hint: text["polkaPiece.assistant.ready.hint"])
                        .accessibilityIdentifier("ml-assistant-ready-\(ready.id)")
                }
            }
        }
    }

    private func face(_ question: String) -> some View {
        HStack(spacing: PolkaSpace.md) {
            Text(question).polkaText(PolkaType.answerLead).multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            PolkaIcon(.right, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.edge).accessibilityHidden(true)
        }
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.md)
        .frame(minHeight: PolkaAssistantMeasure.ready)
    }
}

private struct PolkaAssistantReadyStyle: PolkaPressable {
    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaAssistantMeasure.corner)
        return label
            .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.textMuted)
            .background(state.pressed ? PolkaColor.surfaceSelected : PolkaAssistantMeasure.question, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.controlBorderWidth) }
            .polkaFocusRing(state.focused, cornerRadius: PolkaAssistantMeasure.corner)
    }
}
