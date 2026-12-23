import SwiftUI

/// The open conversation (canvas B-24, B-04): the questions with their answers, the one on its way with what is ready of
/// its answer, and what stands between the question in the field and an answer. A new answer shows from its start (Andrei,
/// 2026-11-18) and grows below; nothing moves while one is read. VoiceOver is told that it has begun and that it is over.
struct PolkaAssistantConversation: View {
    let session: PolkaPieceSession
    @ObservedObject var desk: AssistantDesk
    @ObservedObject var conversations: AssistantConversations
    let consent: AssistantConsent
    let account: (_ signingIn: Bool) -> Void
    let details: (() -> Void)?
    /// «Проверить ещё раз».
    let check: () -> Void
    let send: () -> Void
    let scroll: ScrollViewProxy

    private static let obstacle = "obstacle"
    private static let waiting = "waiting"

    private var text: UIText { session.text }
    private var exchanges: [AssistantExchange] { conversations.current?.exchanges ?? [] }
    private var asked: AssistantExchange? { desk.asked?.exchange }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            // The one on its way among the others, so that its answer stays the same view once it is whole.
            ForEach(exchanges + (desk.askedHere.map { [$0] } ?? [])) { exchange in
                PolkaAssistantQuestion(question: exchange.question)
                answer(exchange).id(exchange.id)
            }
            if desk.askedHere != nil, let phase = desk.phase.key { PolkaAssistantWaiting(words: text[phase]).id(Self.waiting) }
            if let note = desk.standing {
                PolkaAssistantObstacle(note: note, desk: desk, question: desk.question, consent: consent, text: text, account: account,
                                       check: check, send: send)
                    .id(Self.obstacle)
            } else if exchanges.isEmpty, desk.askedHere == nil {
                PolkaAssistantEmpty(pro: desk.hasPro == true, text: text) { account(false) }
                if let unread = conversations.unread { PolkaMissingLine(words: text[unread]) }
            }
        }
        .onAppear {
            // The question on its way first: with no answer yet, the line that says where it is.
            if let here = desk.askedHere, here.reply == nil {
                scroll.scrollTo(Self.waiting, anchor: .bottom)
            } else if let last = desk.askedHere ?? exchanges.last {
                scroll.scrollTo(last.id, anchor: .top)
            }
        }
        .onChange(of: asked?.id) { _, now in
            if now != nil { scroll.scrollTo(Self.waiting, anchor: .bottom) }
        }
        .onChange(of: desk.asked) { before, now in
            if let before, before.exchange.id != now?.exchange.id {
                settled(before.exchange)
            } else if before?.answer == nil, now?.answer != nil, let begun = desk.askedHere {
                scroll.scrollTo(begun.id, anchor: .top)
                announce(text["polkaPiece.assistant.begun"])
            }
        }
    }

    /// The question went and is over: its answer is shown from its start, unless it already is, or what stood in its way,
    /// and VoiceOver says it.
    private func settled(_ asked: AssistantExchange) {
        if let note = desk.standing {
            scroll.scrollTo(Self.obstacle, anchor: .bottom)
            announce(text[note])
        } else if let exchange = exchanges.first(where: { $0.id == asked.id }), let reply = exchange.reply {
            if asked.reply == nil {
                scroll.scrollTo(exchange.id, anchor: .top)
                announce(PolkaAnswerWords(answer: reply, text: text).announced(note: exchange.note))
            } else {
                announce(text[exchange.note.map(AssistantBrokenOff.line) ?? "polkaPiece.assistant.whole"])
            }
        }
    }

    private func announce(_ words: String) {
        UIAccessibility.post(notification: .announcement, argument: words)
    }

    /// The question's answer, or its parts, with why there is no more of it; the words of one kept by 1.x; or why there is
    /// none; the last two with the way to ask again.
    @ViewBuilder private func answer(_ exchange: AssistantExchange) -> some View {
        if let reply = exchange.reply {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaAssistantAnswer(session: session, exchange: exchange, answer: reply, isWhole: exchange.note == nil && exchange.id != asked?.id,
                                     details: details)
                if let note = exchange.note { unanswered(exchange, AssistantBrokenOff.line(note)) }
            }
        } else if let earlier = exchange.earlier {
            PolkaCard { PolkaAssistantLine(words: earlier) }
        } else if let note = exchange.note {
            unanswered(exchange, note)
        }
    }

    private func unanswered(_ exchange: AssistantExchange, _ line: String) -> some View {
        PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaAssistantLine(words: text[line])
                Button(text["polkaPiece.assistant.askAgain"]) { desk.askAgain(exchange) }
                    .buttonStyle(.polka(.normal, place: .panel))
            }
        }
    }
}
