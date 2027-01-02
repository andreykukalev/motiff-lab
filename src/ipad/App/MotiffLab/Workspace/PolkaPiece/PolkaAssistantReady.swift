import SwiftUI

/// «Готовые ответы» (canvas B-04, B-05, B-07b…B-07d, NT-13, NT-16): what the app answers itself about the places or the piece, free, with
/// no network and nothing sent, and in no conversation. The questions to choose from, and in their place the one chosen with its
/// answer, «Все вопросы» back to them and «Обсудить», which begins a conversation from it. VoiceOver is told the answer.
struct PolkaAssistantReady: View {
    let session: PolkaPieceSession
    @ObservedObject var ready: AssistantReadyQuestions
    /// «Указать композитора»; nil where the screen has no way to it.
    let details: (() -> Void)?
    /// Opens the sheet of a bar's chord; nil where no chord of the piece is to be corrected.
    let correct: ((Int) -> Void)?
    /// «Обсудить».
    let discuss: () -> Void
    /// To the panel's top, where the questions and an answer begin.
    let toTop: () -> Void
    /// A question is being answered: a second touch of one asks nothing.
    @State private var answering = false

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaAssistantMeasure.gap) {
            if let answered = ready.answered, let reply = answered.exchange.reply {
                back
                PolkaAssistantQuestion(exchange: answered.exchange, wide: true, text: text)
                PolkaAssistantAnswer(session: session, exchange: answered.exchange, answer: reply, leads: true, writing: nil,
                                     details: details, ask: ask)
                if let correct, let title = chordsTitle(answered.id) {
                    PolkaCorrectChord(chords: session.tools.chords, title: title, text: text, correct: correct)
                        .padding(.horizontal, PolkaSpace.md)
                        .polkaRaised()
                }
                discussRow
            } else if ready.listed.isEmpty {
                // Not before they are read: nothing flashes as the panel opens.
                if ready.isRead { PolkaMissingLine(words: text["polkaPiece.assistant.ready.none"]) }
            } else {
                questions
                Text(text["polkaPiece.assistant.ready.line"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, PolkaSpace.xs)
            }
        }
        .onChange(of: ready.answered?.exchange.id) { _, now in
            toTop()
            guard now != nil, let reply = ready.answered?.exchange.reply else { return }
            UIAccessibility.post(notification: .announcement, argument: PolkaAnswerWords(answer: reply, text: text).announced(note: nil))
        }
    }

    /// Under an answer about the chords of the chosen place the way to correct one, or to name them where too few have a name (brief 4.7.17; canvas B-05); nil
    /// under the others, and for a place that is not the one chosen in the notes, whose chords the sheet is of.
    private func chordsTitle(_ id: String) -> String? {
        let chosen = session.score.selectionModel.selection
        guard let chosen, PolkaPieceAssistant(session).places.map(\.ticks) == [chosen.onset..<chosen.end] else { return nil }
        switch PolkaReadyQuestion(rawValue: id) {
        case .harmony: return text["polkaPiece.harmony.correct"]
        // Offered by itself only with an answer; with none, only the place's own chords can give one.
        case .sameHarmony: return text[ready.answered?.exchange.reply?.listed.isEmpty == true ? "polkaPiece.harmony.nameOwn" : "polkaPiece.harmony.correct"]
        case .returns, nil: return nil
        }
    }

    private var back: some View {
        PolkaPanelBackButton(back: PolkaPanelBack(title: text["polkaPiece.assistant.ready.all"], spoken: text["polkaPiece.assistant.ready.all.spoken"]) {
            PolkaPieceAssistant(session).closeReady()
        })
    }

    private var questions: some View {
        VStack(spacing: 0) {
            ForEach(ready.listed) { question in
                if question.id != ready.listed.first?.id { PolkaRule() }
                Button { ask(question.id) } label: {
                    PolkaAssistantWay(title: question.question)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: 0))
                .accessibilityIdentifier("ml-assistant-ready-\(question.id)")
            }
        }
        .polkaRaised()
    }

    private var discussRow: some View {
        Button(action: discuss) {
            PolkaAssistantWay(title: text["polkaPiece.assistant.discuss"], icon: .ask, detail: text["polkaPiece.assistant.discuss.line"])
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        .polkaRaised()
        .accessibilityIdentifier("ml-assistant-discuss")
    }

    private func ask(_ question: String) {
        guard !answering else { return }
        answering = true
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task {
            await PolkaPieceAssistant(session).answer(ready: question)
            answering = false
        }
    }
}

/// A row of a white card that leads on: a ready question, «Обсудить».
private struct PolkaAssistantWay: View {
    let title: String
    var icon: PolkaIconName?
    var detail: String?

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            if let icon { PolkaIcon(icon, size: PolkaMeasure.iconMedium).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                Text(title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                if let detail { Text(detail).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted) }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink).accessibilityHidden(true)
        }
        .padding(.horizontal, PolkaAssistantMeasure.inset)
        .padding(.vertical, PolkaSpace.sm)
        .frame(minHeight: PolkaAssistantMeasure.ready)
        .contentShape(Rectangle())
    }
}
