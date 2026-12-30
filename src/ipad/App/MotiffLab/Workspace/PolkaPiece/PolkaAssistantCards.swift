import SwiftUI

/// The musician's question in the conversation (canvas B-24, NT-13): amber, at the right, the corner next to its answer sharp.
struct PolkaAssistantQuestion: View {
    let question: String
    /// What it was about: its places or the whole piece.
    let about: String
    let text: UIText

    var body: some View {
        let corner = PolkaAssistantMeasure.corner
        let shape = UnevenRoundedRectangle(topLeadingRadius: corner, bottomLeadingRadius: corner,
                                           bottomTrailingRadius: PolkaMeasure.questionBubbleTail, topTrailingRadius: corner)
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            if !about.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.xs) {
                    PolkaIcon(.note, size: PolkaMeasure.sourceIcon).alignmentGuide(.firstTextBaseline) { $0[.bottom] }
                    Text(about).polkaText(PolkaType.small).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(PolkaColor.textMuted)
            }
            Text(question).polkaText(PolkaType.body.medium).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
            .padding(.horizontal, PolkaAssistantMeasure.inset)
            .padding(.vertical, PolkaSpace.md)
            .background(PolkaAssistantMeasure.question, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.controlBorderWidth) }
            .padding(.leading, PolkaAssistantMeasure.questionLeft)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(about.isEmpty ? question : text.format("polkaPiece.assistant.question.spoken", question, about))
            .accessibilityAddTraits(.isHeader)
    }
}

/// What the assistant or the app says (behavior.md, part 9: «белая карточка: ответ»): white on the sand, the corner next to the
/// question sharp. Every answer, a line of what was done and what stands in the way are drawn on it, with no other sign.
struct PolkaAssistantCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        let corner = PolkaAssistantMeasure.corner
        let shape = UnevenRoundedRectangle(topLeadingRadius: PolkaMeasure.questionBubbleTail, bottomLeadingRadius: corner,
                                           bottomTrailingRadius: corner, topTrailingRadius: corner)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PolkaAssistantMeasure.inset)
            .background(PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(PolkaAssistantMeasure.line, lineWidth: PolkaMeasure.controlBorderWidth).allowsHitTesting(false) }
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

/// An answer on its way (canvas B-24l): where the question is, in words, and the three dots of what is being written.
struct PolkaAssistantWaiting: View {
    let words: String

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            ForEach(Self.dots, id: \.self) { shade in
                Circle().fill(PolkaColor.edge.opacity(shade)).frame(width: PolkaAssistantMeasure.dot, height: PolkaAssistantMeasure.dot)
            }
            PolkaAssistantLine(words: words, style: PolkaType.caption, colour: PolkaColor.textMuted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    /// How dark each of them is, the first the darkest.
    private static let dots = [1, PolkaAssistantMeasure.dotSecond, PolkaAssistantMeasure.dotThird]
}

/// «Спросить ещё раз» under a question with no answer or a broken one. While another question is written in the field or on its
/// way it asks nothing, and a touch says why.
struct PolkaAssistantAskAgain: View {
    let session: PolkaPieceSession
    @ObservedObject var desk: AssistantDesk
    @ObservedObject var question: AssistantQuestion
    let exchange: AssistantExchange

    var body: some View {
        Button(session.text["polkaPiece.assistant.askAgain"]) { desk.askAgain(exchange) }
            .buttonStyle(.polka(.normal, place: .panel))
            .polkaUnavailable(telling: why.map { why in PolkaAction(title: why) { session.show(PolkaSessionNotice(text: why)) } })
    }

    private var why: String? {
        if desk.asked != nil { return session.text["polkaPiece.assistant.send.busy"] }
        return question.words.isEmpty ? nil : session.text["polkaPiece.assistant.askAgain.written"]
    }
}

/// What stands between the question and its answer (brief 4.14.6; canvas B-24k, B-24d): why, that the question waits in the
/// field, and what can be done; that there is no network is the line over the field
/// (PolkaAssistantFootLine). Nothing here sends it but «Отправить ещё раз», which is the musician's own.
struct PolkaAssistantObstacle: View {
    let note: String
    @ObservedObject var desk: AssistantDesk
    @ObservedObject var question: AssistantQuestion
    @ObservedObject var consent: AssistantConsent
    let text: UIText
    let open: (PolkaAssistantLinks.Way) -> Void
    let check: () -> Void
    let send: () -> Void

    var body: some View {
        let recovery = AssistantRecovery.of(note)
        if recovery == .consent, let list = consent.list {
            AssistantConsentCard(list: list, text: text)
        } else {
            PolkaAssistantCard {
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    why
                    way(recovery)
                }
            }
        }
    }

    private var why: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaAssistantLine(words: text[note], style: PolkaType.answerLead)
            if let line = AssistantStanding.line(note, question: !question.words.isEmpty) {
                PolkaAssistantLine(words: text[line], style: PolkaType.caption, colour: PolkaColor.textMuted)
            }
        }
    }

    @ViewBuilder private func way(_ recovery: AssistantRecovery) -> some View {
        switch recovery {
        case .signIn:
            button("polkaSettings.account.signIn", .user, .main) { open(.signIn) }
        case .pro:
            button("polkaPiece.assistant.whatPro", .info, .normal) { open(.settings(.account)) }
        case .key:
            button("padAssistant.key.settings", .gear, .normal) { open(.settings(.ai)) }
        case .checkAgain:
            button("polkaPiece.assistant.checkAgain", .loop, .normal, action: check).disabled(desk.checking)
        case .retry:
            button("polkaPiece.assistant.sendAgain", .loop, .normal) { question.mayGo ? send() : check() }.disabled(desk.checking)
        case .consent, .nothing:
            EmptyView()
        }
    }

    private func button(_ title: String, _ icon: PolkaIconName, _ kind: PolkaButtonStyle.Kind, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { Text(text[title]) } icon: { PolkaIcon(icon, size: PolkaMeasure.iconMedium) }
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(kind))
    }
}
