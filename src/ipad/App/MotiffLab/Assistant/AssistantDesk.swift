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
/// gone (brief 4.14.6), and until it is answered it stays in the field.
@MainActor
final class AssistantDesk: ObservableObject {
    /// The question on its way, shown under the conversation it was asked in.
    struct Asked: Equatable {
        let id: String
        let question: String
        let scope: String
        let chat: AssistantChat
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
    /// The piece has closed.
    private var left = false

    init(consent: AssistantConsent, conversations: AssistantConversations, observations: @escaping @MainActor () -> ObservationsRecord) {
        self.consent = consent
        self.conversations = conversations
        self.observations = observations
    }

    /// The question on its way, while its conversation is the one open (E-assistant-1).
    var askedHere: Asked? { asked?.chat.id == conversations.currentId ? asked : nil }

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
        let sent = Asked(id: UUID().uuidString, question: question.words, scope: ask.scope, chat: chat)
        asked = sent
        let asker = AssistantAsker(consent: consent, step: { [weak self] in self?.phase = $0 }, isOpen: { [weak self] in self?.left == false },
                                   observations: observations)
        let (exchange, answer) = await asker.exchange(sent.question, id: sent.id, in: chat, about: ask)
        asked = nil
        if left {
            if let answer { conversations.arrived(exchange, in: chat, answer: answer) }
            return
        }
        if let note = exchange.note, exchange.done == nil {
            conversations.dropped(chat)
            standing = note
        } else {
            // Unless other words were written meanwhile.
            if question.words == sent.question { question.text = "" }
            hasPro = true
            conversations.join(exchange, to: chat, answer: answer)
        }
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

    /// «Спросить ещё раз» at a question kept with no answer: it goes from its conversation back to the field, or its answer
    /// shows when it has come meanwhile. Nothing while another question is written there or on its way.
    func takeBack(_ exchange: AssistantExchange) async {
        await conversations.refresh()
        guard asked == nil, question.words.isEmpty, conversations.takeBack(exchange) else { return }
        question.text = exchange.question
    }

    /// The piece closes. A question on its way is kept in its conversation with no answer (E-assistant-13); an answer that
    /// still comes takes its place there.
    func leave() {
        guard !left else { return }
        left = true
        guard let asked else { return }
        var exchange = AssistantExchange(id: asked.id, question: asked.question, scope: asked.scope)
        exchange.note = RelayProblem.closed.note
        conversations.join(exchange, to: asked.chat, answer: nil)
    }
}
