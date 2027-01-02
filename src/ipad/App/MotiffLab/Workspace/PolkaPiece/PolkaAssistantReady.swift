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
                                     details: details, ask: ask, chord: chord(answered.id))
                discussRow
            } else if !ready.listed.isEmpty {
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

    /// Under «Куда здесь идёт гармония?» the way to correct a chord of the chosen place (brief 4.7.17; canvas NT-13), and where too few have a name for
    /// «Где ещё звучит эта гармония?» to name them (B-05); nil under the others, and for a place that is not the one chosen in the notes, whose chords
    /// the sheet is of.
    private func chord(_ id: String) -> PolkaCorrectChord? {
        guard let correct, let chosen = session.score.selectionModel.selection,
              PolkaPieceAssistant(session).places.map(\.ticks) == [chosen.onset..<chosen.end] else { return nil }
        let title: String
        switch PolkaReadyQuestion(rawValue: id) {
        case .harmony: title = "polkaPiece.harmony.correct"
        case .sameHarmony where ready.answered?.exchange.reply?.listed.isEmpty == true: title = "polkaPiece.harmony.nameOwn"
        case .sameHarmony, .returns, nil: return nil
        }
        return PolkaCorrectChord(chords: session.tools.chords, title: text[title], ruled: true, text: text, correct: correct)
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
            if let icon { PolkaIcon(icon, size: PolkaMeasure.iconLarge).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                Text(title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                if let detail { Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted) }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            PolkaIcon(.right, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink).accessibilityHidden(true)
        }
        .padding(.horizontal, PolkaAssistantMeasure.inset)
        .padding(.vertical, PolkaSpace.sm)
        .frame(minHeight: PolkaAssistantMeasure.ready)
        .contentShape(Rectangle())
    }
}
