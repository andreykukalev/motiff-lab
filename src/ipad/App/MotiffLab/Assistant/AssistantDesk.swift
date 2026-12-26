import Foundation

/// The question the musician is writing: one for the piece, kept while the panel is closed, the iPad turned or they sign
/// in, and gone only once it is answered. Apart from the desk, so a letter typed draws the field alone.
@MainActor
final class AssistantQuestion: ObservableObject {
    /// The longest question a turn takes, in UTF-16 units (music-core's TurnRequest.MaxQuestion).
    static let longest = 1000

    @Published var text = ""

    /// What goes: the words without the space around them.
    var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var tooLong: Bool { words.utf16.count > Self.longest }
    var mayGo: Bool { !words.isEmpty && !tooLong }
}

/// The assistant's panel in the open piece: what the next question looks at, the question on its way, and why there is no
/// answer now. A question goes only when the musician sends it (`send`): nothing that stood in its way sends it once it is
/// gone (brief 4.14.6), and until it is answered it stays in the field. Its answer shows as it is written, and however it
/// breaks off, the parts shown stay in the conversation, unless the model declined (docs/assistant-answer.md).
@MainActor
final class AssistantDesk: ObservableObject {
    /// The question on its way, shown under the conversation it was asked in, with what is ready of its answer.
    struct Asked: Equatable {
        let chat: AssistantChat
        var exchange: AssistantExchange
        /// The text of what is ready, as the next question sends it; nil before the first part and before the app did anything.
        var answer: String?
    }

    let question = AssistantQuestion()
    @Published private(set) var scope = AssistantScope.selection
    @Published private(set) var asked: Asked?
    @Published private(set) var phase = AssistantPhase.idle
    /// Why there is no answer now, as a UI text key; nil when nothing is known to stand in the way.
    @Published private(set) var standing: String?
    @Published private(set) var checking = false
    /// Whether the account has Pro, by the API's last word; false signed out, nil until it is known.
    @Published private(set) var hasPro: Bool?

    private let consent: AssistantConsent
    private let conversations: AssistantConversations
    private let observations: @MainActor () -> ObservationsRecord
    /// What takes the question on its way to its answer and keeps it.
    private var asking: Task<Void, Never>?
    /// The same of the question stopped last while the app was doing something for it; it is over once that is.
    private var stillActing: Task<Void, Never>?

    init(consent: AssistantConsent, conversations: AssistantConversations, observations: @escaping @MainActor () -> ObservationsRecord) {
        self.consent = consent
        self.conversations = conversations
        self.observations = observations
    }

    /// The question on its way, while its conversation is the one open (E-assistant-1).
    var askedHere: AssistantExchange? { asked?.chat.id == conversations.currentId ? asked?.exchange : nil }

    /// The panel opened, or the musician signed in from it: a gate shown before gives way at once to the field with its
    /// question, and the API is asked how things stand.
    func opened(_ relay: AssistantRelay) async {
        if AssistantRecovery.isGate(standing) { standing = nil }
        await check(relay)
    }

    /// What the API says now (`/assistant/status`): no network or a used-up day is said before anything is typed. The
    /// gates (signing in, Pro, the consent) come with a question (E-assistant-12), so they are said here only where one
    /// already stands.
    func check(_ relay: AssistantRelay) async {
        guard !checking, asked == nil else { return }
        checking = true
        defer { checking = false }
        let (status, problem) = await relay.status()
        // A question sent meanwhile has asked for itself.
        guard asked == nil else { return }
        hasPro = problem == .notSignedIn ? false : status?.pro ?? hasPro
        let note = AssistantStanding.note(status: status, problem: problem)
        standing = AssistantRecovery.isGate(note) && !AssistantRecovery.isGate(standing) ? nil : note
    }

    /// «Отправить вопрос»: the question written goes, if nothing stands in its way; its answer joins the conversation it
    /// was asked in and the field is empty again. One at a time.
    func send(about ask: AssistantAsk) async {
        guard asked == nil, question.mayGo else { return }
        standing = nil
        let chat = conversations.asking()
        let sent = AssistantExchange(id: UUID().uuidString, question: question.words, scope: ask.scope)
        // At once, not when the asker starts: the panel scrolls to the line that says it as the question shows.
        phase = .sending
        asked = Asked(chat: chat, exchange: sent)
        // Stopped, it says nothing more here: another question may be on its way by then.
        let isAsked = { [weak self] in self?.asked?.exchange.id == sent.id }
        let asker = AssistantAsker(
            consent: consent,
            step: { [weak self] in if isAsked() { self?.phase = $0 } },
            observations: observations,
            grown: { [weak self] in if isAsked() { self?.asked = Asked(chat: chat, exchange: $0, answer: $1) } }
        )
        let before = stillActing
        let asking = Task {
            // What the app is still doing for the question before may be what this one asks for (`finishedLate`).
            await before?.value
            guard isAsked() else { return }
            let chat = conversations.chats.first { $0.id == chat.id } ?? chat
            let (exchange, answer) = await asker.exchange(sent.question, id: sent.id, in: chat, about: ask)
            if isAsked() { ended(exchange, answer, in: chat) } else if ask.acts?.did(for: sent.id) == true { finishedLate(exchange, answer, in: chat) }
        }
        self.asking = asking
        await asking.value
    }

    /// The question was stopped while the app was doing something for it, which is done by now: it stays with the
    /// question as what was done before (E-assistant-19), and the question is not left to do it twice, in the field or
    /// sent again already and waiting.
    private func finishedLate(_ exchange: AssistantExchange, _ answer: String?, in chat: AssistantChat) {
        let kept = conversations.kept(exchange.id)
        // With the same line there already, nothing was done since: the question asked once more is a new one.
        guard let answer, let done = exchange.done, kept?.done != done else { return }
        if let again = asked, again.exchange.question == exchange.question, again.exchange.scope == exchange.scope {
            asking?.cancel()
            asked = nil
            phase = .idle
            conversations.dropped(again.chat)
        }
        if let kept, kept.reply != nil || kept.done != nil {
            // Its parts and its cards stay as they are: the musician may have touched one since.
            conversations.finished(exchange.id, done)
        } else if chat.exchanges.isEmpty || conversations.chats.contains(where: { $0.id == chat.id }) {
            if kept != nil { conversations.takeBack(exchange) }
            // The first of a new conversation, as is the question that waits: one conversation, which stays open.
            let next = asked.flatMap { chat.exchanges.isEmpty && $0.chat.exchanges.isEmpty ? $0.chat : nil }
            conversations.join(exchange, to: next ?? chat, answer: answer)
            if asked == nil, conversations.currentId == nil { conversations.open(chat.id) }
        }
        // Another question on its way keeps its words in the field until it is answered.
        guard asked == nil else { return }
        if question.words == exchange.question { question.text = "" }
    }

    /// The question on its way is over: its answer, or the parts of one that broke off, joins the conversation it was
    /// asked in; with nothing of an answer it stays in the field, under what stood in its way.
    private func ended(_ exchange: AssistantExchange, _ answer: String?, in chat: AssistantChat) {
        asked = nil
        guard let answer else {
            conversations.dropped(chat)
            // Its consent was withdrawn, and the model chosen since has its own: nothing is left to agree to.
            standing = exchange.note == RelayProblem.consent.note && consent.isGiven ? nil : exchange.note
            return
        }
        // Unless other words were written meanwhile.
        if question.words == exchange.question { question.text = "" }
        hasPro = true
        conversations.join(exchange, to: chat, answer: answer)
    }

    /// The panel closes: the question on its way is stopped, and the model with it (E-assistant-15). The parts shown stay
    /// in its conversation, and so does what the app did for it (E-assistant-19); with neither yet the question is back in
    /// the field.
    func stop() {
        guard let asked else { return }
        asking?.cancel()
        // Only a tool's call goes on once its question is cancelled.
        if phase == .lookingUp { stillActing = asking }
        phase = .idle
        var exchange = asked.exchange
        exchange.note = RelayProblem.closed.note
        ended(exchange, asked.answer, in: asked.chat)
        standing = nil
    }

    /// «Согласиться» in the consent's card: the question is back in the field, to be sent.
    func agree() async {
        await consent.agree()
        standing = nil
    }

    /// «Не сейчас»: nothing changes, the question is back in the field.
    func notNow() {
        standing = nil
    }

    /// What the next question looks at: the whole piece, or the selection.
    func choose(wholePiece: Bool, selection: ScoreSelection?) {
        scope = .choose(wholePiece: wholePiece, selection: selection)
        placeChanged()
    }

    /// The place asked about is another: what was wrong with the one before is no longer said.
    func placeChanged() {
        if AssistantRecovery.isAboutPlace(standing) { standing = nil }
    }

    /// «Спросить ещё раз»: a question kept with no answer goes from its conversation back to the field; one whose answer
    /// broke off is written there again and stays with its parts. Nothing while another question is written there or on
    /// its way.
    func askAgain(_ exchange: AssistantExchange) {
        guard asked == nil, question.words.isEmpty else { return }
        if exchange.reply == nil { conversations.takeBack(exchange) }
        question.text = exchange.question
    }

    /// The piece closes: as with its panel, and a question with no part of its answer yet is kept in its conversation,
    /// since the field goes too (E-assistant-13).
    func leave() {
        guard let asked else { return }
        stop()
        guard asked.answer == nil else { return }
        var exchange = asked.exchange
        exchange.note = RelayProblem.closed.note
        conversations.join(exchange, to: asked.chat, answer: nil)
    }
}
