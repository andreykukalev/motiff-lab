import SwiftUI

/// The middle of «Разговор» (canvas B-24, B-15): the open conversation, its questions with their answers, the one on its way with what
/// is ready of its answer, and what stands between the question in the field and an answer; with nothing asked yet and no
/// network, that the ready answers need none. A new answer shows from its start (Andrei,
/// 2026-11-18) and grows below; nothing moves while one is read.
struct PolkaAssistantConversation: View {
    let session: PolkaPieceSession
    @ObservedObject var desk: AssistantDesk
    @ObservedObject var conversations: AssistantConversations
    let consent: AssistantConsent
    let observationCards: AssistantObservationCards
    let open: (PolkaAssistantLinks.Way) -> Void
    let details: (() -> Void)?
    /// «Проверить ещё раз».
    let check: () -> Void
    let send: () -> Void
    let scroll: ScrollViewProxy

    private static let obstacle = "obstacle"
    private static let waiting = "waiting"

    @Environment(\.polkaPanelLeft) private var left

    private var text: UIText { session.text }
    private var exchanges: [AssistantExchange] { conversations.current?.exchanges ?? [] }
    private var asked: AssistantExchange? { desk.asked?.exchange }
    /// Where the question of this conversation is on its way, in words; nil while none is.
    private var writing: String? { desk.askedHere == nil ? nil : desk.phase.key.map { text[$0] } }

    /// The last question, and whether its answer has begun: what a panel closed there showed last.
    static func newest(_ desk: AssistantDesk, _ conversations: AssistantConversations) -> String? {
        (desk.askedHere ?? conversations.current?.exchanges.last).map { "\($0.id) \($0.reply != nil)" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaAssistantMeasure.gap) { conversation }
        .onAppear(perform: appeared)
        .onChange(of: Self.newest(desk, conversations)) { _, now in left?.last = now }
        .onChange(of: conversations.currentId) { before, now in
            // «Новый разговор» from a long one; another opened shows its newest.
            if desk.askedHere == nil, before != now { showNewest() }
        }
        .onChange(of: asked?.id) { _, now in
            if now != nil { scroll.scrollTo(Self.waiting, anchor: .bottom) }
        }
        .onChange(of: desk.asked) { before, now in
            if let before, before.exchange.id != now?.exchange.id {
                settled(before.exchange)
            } else if before?.answer == nil, now?.answer != nil, let begun = desk.askedHere {
                scroll.scrollTo(begun.id, anchor: .top)
            }
        }
    }

    @ViewBuilder private var conversation: some View {
        let offline = desk.standing == RelayProblem.offline.note
        let begun = !exchanges.isEmpty || desk.askedHere != nil
        // The one on its way among the others, so that its answer stays the same view once it is whole.
        ForEach(exchanges + (desk.askedHere.map { [$0] } ?? [])) { exchange in
            PolkaAssistantQuestion(exchange: exchange, text: text)
            answer(exchange).id(exchange.id)
        }
        // Once some of it is there, its own card says that it goes on.
        if desk.askedHere?.reply?.isEmpty ?? true, let writing { PolkaAssistantCard { PolkaAssistantWaiting(words: writing) }.id(Self.waiting) }
        if let note = desk.standing, !offline {
            PolkaAssistantObstacle(note: note, desk: desk, question: desk.question, consent: consent, text: text, open: open,
                                   check: check, send: send)
                .id(Self.obstacle)
        }
        if !begun, let unread = conversations.unread { PolkaMissingLine(words: text[unread]) }
        if !begun, offline {
            Text(text["polkaPiece.assistant.offline.empty"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, PolkaAssistantMeasure.inset)
                .padding(.vertical, PolkaSpace.xxl)
        }
    }

    /// The offer made last in the open conversation, which the draft's sheet shows by itself.
    private var newestOffer: String? {
        exchanges.last?.proposals?.last { $0.shown != nil }?.id
    }

    private func appeared() {
        // Why a question got no answer while the panel was closed is told before anything else.
        if let note = desk.standing, note != RelayProblem.offline.note {
            left?.scroll = 0
            left?.last = Self.newest(desk, conversations)
            return showNewest()
        }
        // The panel opened again on what it showed as it closed is where it was (PolkaPanelScroll); on something newer it goes there.
        let shown = left?.last
        left?.last = Self.newest(desk, conversations)
        if let shown, shown == Self.newest(desk, conversations) { return }
        left?.scroll = 0
        showNewest()
    }

    /// Scrolls to what stands in the way, from its start, for the consent is longer than the panel (B-24d), else to the newest question's answer from its start; with none yet, to the line that says
    /// where the question is.
    private func showNewest() {
        if let note = desk.standing, note != RelayProblem.offline.note {
            scroll.scrollTo(Self.obstacle, anchor: .top)
        } else if let here = desk.askedHere, here.reply == nil {
            scroll.scrollTo(Self.waiting, anchor: .bottom)
        } else if let last = desk.askedHere ?? exchanges.last {
            scroll.scrollTo(last.id, anchor: .top)
        }
    }

    /// The question went and is over: its answer is shown from its start, unless it already is, or what stood in its way.
    private func settled(_ asked: AssistantExchange) {
        if desk.standing != nil {
            scroll.scrollTo(Self.obstacle, anchor: .top)
        } else if asked.reply == nil, let exchange = exchanges.first(where: { $0.id == asked.id }), exchange.note != AssistantBrokenOff.stopped {
            scroll.scrollTo(exchange.id, anchor: .top)
        }
    }

    /// What the app did for the question, then what the assistant answered, then, once that is over, what the musician asked to
    /// remember; nothing while the question has only gone.
    @ViewBuilder private func answer(_ exchange: AssistantExchange) -> some View {
        if exchange.done != nil || exchange.reply != nil || exchange.id != asked?.id {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let done = exchange.done {
                    PolkaAssistantDone(acts: session.tools.acts, question: exchange.id, done: done, busy: desk.asked != nil, text: text)
                }
                reply(exchange)
                if exchange.id != asked?.id {
                    ForEach((exchange.proposals ?? []).filter { $0.shown != nil }) { proposal in
                        PolkaAssistantTryCard(proposal: proposal, newest: proposal.id == newestOffer, drafts: session.tools.drafts, conversations: conversations, text: text)
                    }
                    ForEach(exchange.observations ?? []) { PolkaAssistantObservationCard(offer: $0, cards: observationCards, text: text) }
                }
            }
        }
    }

    /// The question's answer where it says more than that it is done, or its parts, with why there is no more of it; the
    /// words of one kept by 1.x; or why there is none; the last two with the way to ask again.
    @ViewBuilder private func reply(_ exchange: AssistantExchange) -> some View {
        if let reply = exchange.reply {
            if !reply.isEmpty {
                PolkaAssistantAnswer(session: session, exchange: exchange, answer: reply, leads: exchange.note != nil || exchange.id == asked?.id,
                                     writing: exchange.id == asked?.id ? writing : nil, details: details, ask: nil)
            }
            if let note = exchange.note { unanswered(exchange, AssistantBrokenOff.line(note)) }
        } else if let earlier = exchange.earlier {
            PolkaAssistantCard { PolkaAssistantLine(words: earlier) }
        } else if let note = exchange.note {
            unanswered(exchange, exchange.done == nil ? note : PolkaAssistantSpoken.unanswered(note))
        }
    }

    /// Without the way to ask again where the app did something for the question: it would do it twice.
    private func unanswered(_ exchange: AssistantExchange, _ line: String) -> some View {
        PolkaAssistantCard {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaAssistantLine(words: text[line])
                if exchange.done == nil { PolkaAssistantAskAgain(session: session, desk: desk, question: desk.question, exchange: exchange) }
            }
        }
    }
}
