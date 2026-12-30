import SwiftUI

/// The musician's question in the conversation (canvas B-24): on `question-bubble`, its last corner sharp.
struct PolkaAssistantQuestion: View {
    let question: String

    var body: some View {
        Text(question).polkaText(PolkaType.body.strong).foregroundStyle(PolkaColor.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.md)
            .background(PolkaColor.questionBubble,
                        in: UnevenRoundedRectangle(topLeadingRadius: PolkaRadius.lg, bottomLeadingRadius: PolkaRadius.lg,
                                                   bottomTrailingRadius: PolkaMeasure.questionBubbleTail, topTrailingRadius: PolkaRadius.lg))
            .accessibilityAddTraits(.isHeader)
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

/// Where a question on its way is («Ассистент отвечает…»), in its answer's place.
struct PolkaAssistantWaiting: View {
    let words: String

    var body: some View {
        PolkaCard { PolkaAssistantLine(words: words, colour: PolkaColor.textMuted) }
            .accessibilityAddTraits(.updatesFrequently)
    }
}

/// A conversation with nothing asked yet (canvas B-04): what may be asked; without Pro, that the talk is part of it and
/// what else is. The ready questions of the board come with the answers the app gives without the model (stage 4).
struct PolkaAssistantEmpty: View {
    /// The account has Pro.
    let pro: Bool
    let text: UIText
    let whatPro: () -> Void

    var body: some View {
        PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                HStack(spacing: PolkaSpace.sm) {
                    Text(text["polkaPiece.assistant.empty"]).polkaText(PolkaType.cardTitle).foregroundStyle(PolkaColor.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if !pro { PolkaProMark() }
                }
                PolkaAssistantLine(words: text[pro ? "polkaPiece.assistant.empty.line" : "polkaPiece.assistant.empty.pro"])
                if !pro {
                    VStack(spacing: 0) {
                        PolkaRule(colour: PolkaColor.hair)
                        PolkaAssistantActionButton(title: text["polkaPiece.assistant.whatPro"], icon: .info, chevron: true, action: whatPro)
                    }
                }
            }
        }
    }
}

/// What stands between the question and its answer (brief 4.14.6; canvas B-24k, B-24d, B-15): why, that the question
/// waits here, and what can be done. Where the field gives way (signing in, the consent), the question shows here.
/// Nothing here sends it but «Отправить ещё раз», which is the musician's own.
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
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if [.signIn, .consent].contains(recovery), !question.words.isEmpty { PolkaAssistantQuestion(question: question.words) }
            if recovery == .consent, let list = consent.list {
                AssistantConsentCard(list: list, text: text)
            } else {
                PolkaCard {
                    VStack(alignment: .leading, spacing: PolkaSpace.md) {
                        why
                        way(recovery)
                    }
                }
            }
        }
    }

    private var why: some View {
        HStack(alignment: .top, spacing: PolkaSpace.md) {
            if note == RelayProblem.offline.note {
                PolkaIcon(.wifioff, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink)
                    .frame(width: PolkaSize.panelIconTile, height: PolkaSize.panelIconTile)
                    .background(PolkaColor.surface3, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaAssistantLine(words: text[note], style: PolkaType.answerLead)
                if let line = AssistantStanding.line(note, question: !question.words.isEmpty) {
                    PolkaAssistantLine(words: text[line], style: PolkaType.caption, colour: PolkaColor.textMuted)
                }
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
