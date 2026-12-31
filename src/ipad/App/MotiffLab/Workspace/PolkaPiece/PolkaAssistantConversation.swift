import SwiftUI

/// The middle of the assistant's panel, on sand (canvas B-24, B-04): the open conversation, its questions with their answers, the
/// one on its way with what is ready of its answer, and what stands between the question in the field and an answer; or, with
/// nothing asked yet and by «Готовые вопросы», the ready questions. A new answer shows from its start (Andrei,
/// 2026-11-18) and grows below; nothing moves while one is read. VoiceOver is told that it has begun and that it is over.
struct PolkaAssistantConversation: View {
    let session: PolkaPieceSession
    @ObservedObject var desk: AssistantDesk
    @ObservedObject var conversations: AssistantConversations
    @ObservedObject var ready: AssistantReadyQuestions
    let consent: AssistantConsent
    let observationCards: AssistantObservationCards
    /// The ready questions show in the conversation's place.
    @Binding var choosing: Bool
    let open: (PolkaAssistantLinks.Way) -> Void
    let details: (() -> Void)?
    /// «Проверить ещё раз».
    let check: () -> Void
    let send: () -> Void
    let scroll: ScrollViewProxy

    private static let obstacle = "obstacle"
    private static let waiting = "waiting"
    /// The exchange of the ready question answered last, to be shown from its start.
    @State private var answeredReady: String?
    /// A ready question is being answered: a second touch of one asks nothing.
    @State private var answering = false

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
        VStack(alignment: .leading, spacing: PolkaAssistantMeasure.gap) {
            if choosing {
                PolkaAssistantReady(ready: ready, busy: desk.asked != nil, text: text, ask: ask)
            } else {
                conversation
            }
        }
        .onAppear(perform: appeared)
        .onChange(of: Self.newest(desk, conversations)) { _, now in left?.last = now }
        .onChange(of: answeredReady) { _, now in
            guard let now, let exchange = exchanges.first(where: { $0.id == now }) else { return }
            scroll.scrollTo(now, anchor: .top)
            announce(answered(exchange) ?? "")
        }
        // Back from the ready questions.
        .onChange(of: choosing) { _, now in if !now { showNewest() } }
        .onChange(of: asked?.id) { _, now in
            if now != nil { scroll.scrollTo(Self.waiting, anchor: .bottom) }
        }
        .onChange(of: desk.asked) { before, now in
            if let before, before.exchange.id != now?.exchange.id {
                // What it came to stands in the conversation, not among the ready questions.
                if Self.leavesReady(before.chat.id, current: conversations.currentId, standing: desk.standing) { choosing = false }
                settled(before.exchange)
            } else if before?.answer == nil, now?.answer != nil, let begun = desk.askedHere {
                scroll.scrollTo(begun.id, anchor: .top)
            }
            if before?.exchange.reply == nil, now?.exchange.reply != nil, desk.askedHere != nil { announce(text["polkaPiece.assistant.begun"]) }
        }
    }

    @ViewBuilder private var conversation: some View {
        let offline = desk.standing == RelayProblem.offline.note
        let begun = !exchanges.isEmpty || desk.askedHere != nil
        // The one on its way among the others, so that its answer stays the same view once it is whole.
        ForEach(exchanges + (desk.askedHere.map { [$0] } ?? [])) { exchange in
            PolkaAssistantQuestion(question: exchange.question, about: PolkaPieceAssistant.about(exchange, text), text: text)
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
        // Before the first question, and wherever there is no network, whose line stands in the place of «Готовые вопросы».
        // They need neither the account nor Pro, so they stand under those gates too; the consent's list stands alone.
        if desk.standing.map(AssistantRecovery.of) != .consent, offline || !begun || AssistantRecovery.isGate(desk.standing) {
            PolkaAssistantReady(ready: ready, busy: desk.asked != nil, text: text, ask: ask)
        }
    }

    /// The offer made last in the open conversation, which the draft's sheet shows by itself.
    private var newestOffer: String? {
        exchanges.last?.proposals?.last { $0.shown != nil }?.id
    }

    /// Whether a question that is over, asked in the conversation `chat`, takes the ready questions off the screen.
    static func leavesReady(_ chat: String, current: String?, standing: String?) -> Bool {
        standing != nil || current == nil || current == chat
    }

    private func appeared() {
        // Why a question got no answer while the panel was closed is told before anything else.
        if let note = desk.standing, note != RelayProblem.offline.note {
            choosing = false
            left?.scroll = 0
            left?.last = Self.newest(desk, conversations)
            return showNewest()
        }
        // The panel opened again on what it showed as it closed is where it was (PolkaPanelScroll); on something newer it goes there.
        let shown = left?.last
        left?.last = Self.newest(desk, conversations)
        if let shown, shown == Self.newest(desk, conversations) { return }
        choosing = false
        left?.scroll = 0
        showNewest()
    }

    /// Scrolls to what stands in the way, else to the newest question's answer from its start; with none yet, to the line that says
    /// where the question is.
    private func showNewest() {
        if let note = desk.standing, note != RelayProblem.offline.note {
            scroll.scrollTo(Self.obstacle, anchor: .bottom)
        } else if let here = desk.askedHere, here.reply == nil {
            scroll.scrollTo(Self.waiting, anchor: .bottom)
        } else if let last = desk.askedHere ?? exchanges.last {
            scroll.scrollTo(last.id, anchor: .top)
        }
    }

    /// The app's own question answered at once, in the conversation.
    private func ask(_ ready: String) {
        guard !answering else { return }
        answering = true
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task {
            defer { answering = false }
            guard let answered = await PolkaPieceAssistant(session).answer(ready: ready) else { return }
            choosing = false
            answeredReady = answered
        }
    }

    /// The question went and is over: its answer is shown from its start, unless it already is, or what stood in its way,
    /// and VoiceOver says it.
    private func settled(_ asked: AssistantExchange) {
        if let note = desk.standing {
            scroll.scrollTo(Self.obstacle, anchor: .bottom)
            announce(text[note])
        } else if let exchange = exchanges.first(where: { $0.id == asked.id }), exchange.note != AssistantBrokenOff.stopped {
            // One that was stopped is told by the button that stopped it.
            let said = asked.reply == nil ? answered(exchange) : text[exchange.note.map(AssistantBrokenOff.line) ?? "polkaPiece.assistant.whole"]
            if asked.reply == nil { scroll.scrollTo(exchange.id, anchor: .top) }
            let toRemember = exchange.observations.map { _ in text["polkaPiece.assistant.remember"] }
            announce([exchange.done?.spoken, said, toRemember].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " "))
        }
    }

    private func announce(_ words: String) {
        UIAccessibility.post(notification: .announcement, argument: words)
    }

    /// What VoiceOver is told of an answer that came at once, or of none after what the app did.
    private func answered(_ exchange: AssistantExchange) -> String? {
        exchange.reply.map { PolkaAnswerWords(answer: $0, text: text).announced(note: exchange.note) } ?? exchange.note.map { text[Self.unanswered($0)] }
    }

    /// Why there is no answer after what the app did; closed by the musician, it says only that.
    private static func unanswered(_ note: String) -> String {
        note == RelayProblem.closed.note ? AssistantBrokenOff.line(note) : note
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
                PolkaAssistantAnswer(session: session, exchange: exchange, answer: reply, isWhole: exchange.note == nil && exchange.id != asked?.id,
                                     writing: exchange.id == asked?.id ? writing : nil, details: details, ask: asks(exchange))
            }
            if let note = exchange.note { unanswered(exchange, AssistantBrokenOff.line(note)) }
        } else if let earlier = exchange.earlier {
            PolkaAssistantCard { PolkaAssistantLine(words: earlier) }
        } else if let note = exchange.note {
            unanswered(exchange, exchange.done == nil ? note : Self.unanswered(note))
        }
    }

    /// Asks another ready question from under this answer, while it would be about the same place and no other is on its way.
    private func asks(_ exchange: AssistantExchange) -> ((String) -> Void)? {
        desk.asked == nil && exchange.scope == ready.scope ? ask : nil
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
