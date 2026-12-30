import Foundation

/// The question the musician is writing: one for the piece, kept while the panel is closed, the iPad turned or they sign
/// in. Sent, it stands in the conversation, and it is back in the field when it got no answer. Apart from
/// the desk, so a letter typed draws the field alone.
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
/// gone (brief 4.14.6), and with no answer it is in the field again. Its answer shows as it is written, and however it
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
    /// What the next question is about; it stays for the next ones of the conversation.
    @Published private(set) var places = AssistantPlaces()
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
    /// Why the last question that was stopped has no more of its answer: the piece closed, or the musician stopped it.
    private var halted = RelayProblem.closed.note

    init(consent: AssistantConsent, conversations: AssistantConversations, observations: @escaping @MainActor () -> ObservationsRecord) {
        self.consent = consent
        self.conversations = conversations
        self.observations = observations
    }

    /// The question on its way, while its conversation is the one open (E-assistant-1).
    var askedHere: AssistantExchange? { asked?.chat.id == conversations.currentId ? asked?.exchange : nil }

    /// The panel opened: the API is asked how things stand. Why a question got no answer, while the panel was closed too, is
    /// still said where the API's word does not take it back; it knows nothing of the consent.
    func opened(_ relay: AssistantRelay) async {
        let kept = standing.flatMap { note in
            AssistantRecovery.isOfQuestion(note) || AssistantRecovery.of(note) == .consent && !consent.isGiven ? note : nil
        }
        await look(relay, keeping: kept)
    }

    /// The musician signed in, bought Pro or chose another model or key: a gate or a refusal of the old key shown
    /// before gives way at once to the field with its question.
    func accountChanged(_ relay: AssistantRelay) async {
        if AssistantRecovery.isGate(standing) || standing.map(AssistantRecovery.of) == .key { standing = nil }
        await opened(relay)
    }

    /// What the API says now (`/assistant/status`): no network or a used-up day is said before anything is typed. The
    /// gates (signing in, Pro, the consent) come with a question (E-assistant-12), so they are said here only where one
    /// already stands.
    func check(_ relay: AssistantRelay) async {
        await look(relay, keeping: nil)
    }

    /// `kept` stays said unless something else stands in the way now, or it was taken back while the API was asked.
    private func look(_ relay: AssistantRelay, keeping kept: String?) async {
        guard !checking, asked == nil else { return }
        checking = true
        defer { checking = false }
        let (status, problem) = await relay.status()
        // A question sent meanwhile has asked for itself.
        guard asked == nil else { return }
        hasPro = problem == .notSignedIn ? false : status?.pro ?? hasPro
        let still = standing == kept ? kept : nil
        let note = AssistantStanding.note(status: status, problem: problem)
        standing = AssistantRecovery.isGate(note) && !AssistantRecovery.isGate(standing) ? still : note ?? still
    }

    /// «Отправить вопрос»: the question written goes, if nothing stands in its way; its answer joins the conversation it
    /// was asked in. The field is empty at once, for the next one to be written. One at a time.
    func send(about ask: AssistantAsk) async {
        guard asked == nil, question.mayGo else { return }
        standing = nil
        let chat = conversations.asking()
        let sent = AssistantExchange(id: UUID().uuidString, question: question.words, scope: ask.scope)
        // At once, not when the asker starts: the panel scrolls to the line that says it as the question shows.
        phase = .sending
        asked = Asked(chat: chat, exchange: sent)
        question.text = ""
        // The piece closed, it says nothing more here.
        let isAsked = { [weak self] in self?.asked?.exchange.id == sent.id }
        let asker = AssistantAsker(
            consent: consent,
            step: { [weak self] in if isAsked() { self?.phase = $0 } },
            observations: observations,
            grown: { [weak self] in if isAsked() { self?.asked = Asked(chat: chat, exchange: $0, answer: $1) } }
        )
        let asking = Task {
            guard isAsked() else { return }
            let (exchange, answer) = await asker.exchange(sent.question, id: sent.id, in: chat, about: ask)
            if isAsked() { ended(exchange, answer, in: chat) } else if ask.acts?.did(for: sent.id) == true { finishedLate(exchange, answer, in: chat) }
        }
        self.asking = asking
        await asking.value
    }

    /// The piece closed, or the answer was stopped, while the app was doing something for the question, which is done by now: it
    /// stays with the question (E-assistant-19), beside the parts and the cards already shown.
    private func finishedLate(_ exchange: AssistantExchange, _ answer: String?, in chat: AssistantChat) {
        guard let answer, let done = exchange.done else { return }
        var exchange = exchange
        if exchange.note == RelayProblem.closed.note { exchange.note = halted }
        guard let kept = conversations.kept(exchange.id) else {
            // Stopped before anything showed: the question is back in the field, where it would be done twice.
            let isBack = question.words == exchange.question
            if isBack { question.text = "" }
            conversations.join(exchange, to: chat, answer: answer)
            if isBack, conversations.currentId == nil { conversations.open(chat.id) }
            return
        }
        guard kept.done != done else { return }
        if kept.reply != nil || kept.done != nil {
            conversations.finished(exchange.id, done)
        } else {
            conversations.takeBack(exchange)
            conversations.join(exchange, to: chat, answer: answer)
        }
    }

    /// The question on its way is over: its answer, or the parts of one that broke off, joins the conversation it was
    /// asked in; with nothing of an answer it is back in the field, under what stood in its way, or, where other words were
    /// written there meanwhile, kept in its conversation to be asked again.
    private func ended(_ exchange: AssistantExchange, _ answer: String?, in chat: AssistantChat) {
        asked = nil
        guard let answer else {
            // Its consent was withdrawn, and the model chosen since has its own: nothing is left to agree to.
            standing = exchange.note == RelayProblem.consent.note && consent.isGiven ? nil : exchange.note
            guard !question.words.isEmpty else {
                question.text = exchange.question
                return conversations.dropped(chat)
            }
            conversations.join(exchange, to: chat, answer: nil)
            // Its own card in the conversation says why.
            if !AssistantRecovery.isGate(standing), standing != RelayProblem.offline.note { standing = nil }
            return
        }
        hasPro = true
        conversations.join(exchange, to: chat, answer: answer)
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

    /// Changes what the next question is about (`AssistantPlaces`): what was wrong with the places before is no longer said.
    func place(_ change: (inout AssistantPlaces) -> Void) {
        var changed = places
        change(&changed)
        guard changed != places else { return }
        if changed.attached != places.attached, AssistantRecovery.isAboutPlace(standing) { standing = nil }
        places = changed
    }

    /// «Спросить ещё раз»: a question kept with no answer goes from its conversation back to the field; one whose answer
    /// broke off is written there again and stays with its parts. Nothing while another question is written there or on
    /// its way.
    func askAgain(_ exchange: AssistantExchange) {
        guard asked == nil, question.words.isEmpty else { return }
        if exchange.reply == nil { conversations.takeBack(exchange) }
        question.text = exchange.question
    }

    /// A question the app answers itself (#1181): it joins the open conversation answered, and nothing goes anywhere. Its
    /// exchange's id; nil while another question is on its way.
    func answer(_ ready: AssistantReadyQuestion, about scope: String) -> String? {
        guard asked == nil else { return nil }
        var exchange = AssistantExchange(id: UUID().uuidString, question: ready.question, scope: scope)
        exchange.reply = ready.answer
        // With no network that is still so; what an earlier question met has been read.
        if standing != RelayProblem.offline.note { standing = nil }
        conversations.join(exchange, to: conversations.asking(), answer: ready.text)
        return exchange.id
    }

    /// «Остановить» (canvas B-24l): the model is stopped as the piece's closing stops it. The parts shown stay, and so does what
    /// the app did; with neither yet the question is back in the field.
    func stop() {
        guard let asked = halt(AssistantBrokenOff.stopped) else { return }
        ended(asked.exchange, asked.answer, in: asked.chat)
        standing = nil
    }

    /// The question on its way with nothing more to come of it: no turn goes, no tool runs, and the model's request ends.
    private func halt(_ note: String) -> Asked? {
        guard var asked else { return nil }
        asking?.cancel()
        phase = .idle
        halted = note
        asked.exchange.note = note
        return asked
    }

    /// The piece closes, not its panel (E-assistant-15): the question on its way is stopped, and the model with it
    /// (E-assistant-13). The parts shown stay in its conversation, and so does what the app did for it; with neither yet the
    /// question is kept there, since the field goes too.
    func leave() {
        guard let closed = halt(RelayProblem.closed.note) else { return }
        asked = nil
        standing = nil
        conversations.join(closed.exchange, to: closed.chat, answer: closed.answer)
    }
}
