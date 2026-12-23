import SwiftUI

/// The open conversation (canvas B-24, B-04): the questions with their answers, the one on its way, and what stands
/// between the question in the field and an answer. A new answer shows from its start and is announced (Andrei,
/// 2026-11-18); nothing moves while one is read.
struct PolkaAssistantConversation: View {
    let session: PolkaPieceSession
    @ObservedObject var desk: AssistantDesk
    @ObservedObject var conversations: AssistantConversations
    let consent: AssistantConsent
    let observationCards: AssistantObservationCards
    let account: (_ signingIn: Bool) -> Void
    let details: (() -> Void)?
    /// «Проверить ещё раз».
    let check: () -> Void
    let send: () -> Void
    let scroll: ScrollViewProxy

    private static let obstacle = "obstacle"

    private var text: UIText { session.text }
    private var exchanges: [AssistantExchange] { conversations.current?.exchanges ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            ForEach(exchanges) { exchange in
                PolkaAssistantQuestion(question: exchange.question)
                answer(exchange).id(exchange.id)
            }
            if let asked = desk.askedHere {
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    PolkaAssistantQuestion(question: asked.question)
                    if let phase = desk.phase.key { PolkaAssistantWaiting(words: text[phase]) }
                }
                .id(asked.id)
            }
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
            guard let last = exchanges.last else { return }
            scroll.scrollTo(last.id, anchor: .top)
        }
        .onChange(of: desk.asked) { before, now in
            if let now { scroll.scrollTo(now.id, anchor: .bottom) } else if let before { settled(before) }
        }
    }

    /// The question went and is over: its answer is shown from its start, or what stood in its way, and VoiceOver says it.
    private func settled(_ asked: AssistantDesk.Asked) {
        if let note = desk.standing {
            scroll.scrollTo(Self.obstacle, anchor: .bottom)
            announce(text[note])
        } else if let exchange = exchanges.first(where: { $0.id == asked.id }), let reply = exchange.reply {
            scroll.scrollTo(exchange.id, anchor: .top)
            let point = PolkaAnswerWords(answer: reply, text: text).announced
            let card = exchange.observations == nil ? "" : text["polkaPiece.assistant.remember"]
            announce([point, card].filter { !$0.isEmpty }.joined(separator: " "))
        }
    }

    private func announce(_ words: String) {
        UIAccessibility.post(notification: .announcement, argument: words)
    }

    /// The question's answer; the words of one kept by 1.x; or why there is none, with the way to ask it again.
    @ViewBuilder private func answer(_ exchange: AssistantExchange) -> some View {
        if let reply = exchange.reply {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if reply.said != .done || !reply.lead.isEmpty || !reply.parts.isEmpty {
                    PolkaAssistantAnswer(session: session, exchange: exchange, answer: reply, details: details)
                }
                ForEach(exchange.observations ?? []) { PolkaAssistantObservationCard(offer: $0, cards: observationCards, text: text) }
            }
        } else if let earlier = exchange.earlier {
            PolkaCard { PolkaAssistantLine(words: earlier) }
        } else if let note = exchange.note {
            PolkaCard {
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    PolkaAssistantLine(words: text[note])
                    Button(text["polkaPiece.assistant.askAgain"]) { Task { await desk.takeBack(exchange) } }
                        .buttonStyle(.polka(.normal, place: .panel))
                }
            }
        }
    }
}
