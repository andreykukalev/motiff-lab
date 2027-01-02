import Foundation

/// A question the app answers itself, with its answer (music-core's `assistant.ready`; docs/assistant-answer.md, «A ready
/// answer»): no model, no network and nothing sent.
struct AssistantReadyQuestion: Decodable, Equatable, Sendable, Identifiable {
    /// What an action under another answer asks it by («Где ещё в пьесе»): "place.sameHarmony".
    let id: String
    let question: String
    /// Offered among the ready questions; false for one asked only from under an answer.
    let listed: Bool
    /// The answer as a conversation begun from it keeps it (`AssistantConversations.discuss`).
    let text: String
    let answer: AssistantAnswer
}

/// What `assistant.ready` answers.
struct AssistantReadyAnswer: Decodable, Sendable {
    let questions: [AssistantReadyQuestion]
}

/// The ready questions about the places the question is about, or the whole piece: the one owner of what is offered now. Music-core tells
/// only those it can answer there. The answer open is here too, in no conversation until it is discussed.
@MainActor
final class AssistantReadyQuestions: ObservableObject {
    /// What the questions are about, in the words an exchange keeps (`AssistantExchange.scope`).
    @Published private(set) var scope = ""
    @Published private var questions: [AssistantReadyQuestion] = []
    /// Whether they have been read, so that none is known to be none.
    @Published private(set) var isRead = false
    /// The question answered last and still open; nil while the questions are to be chosen from.
    @Published private(set) var answered: Answered?
    private var places: [Range<Double>]?
    /// The readings begun so far.
    private var reading = 0

    struct Answered: Equatable, Sendable {
        /// The question's (`AssistantReadyQuestion.id`).
        let id: String
        let exchange: AssistantExchange
        /// The answer as a conversation's history keeps it.
        let text: String
    }

    var listed: [AssistantReadyQuestion] { questions.filter(\.listed) }

    func question(_ id: String) -> AssistantReadyQuestion? { questions.first { $0.id == id } }

    /// Reads them anew about `places` of `piece` (none: the whole piece), off the main thread. Another reading begun meanwhile wins.
    /// An answer about other places than these closes, and so does one that is another now, for the notes or their chords have changed.
    func read(_ piece: Int32, about places: [Range<Double>], scope: String) async {
        reading += 1
        let mine = reading
        let read: PieceCore.Answer<AssistantReadyAnswer> = await PieceCore(piece: piece).readyQuestions(about: places)
        guard mine == reading else { return }
        self.scope = scope
        questions = read.value?.questions ?? []
        isRead = true
        if let open = answered, self.places != places || question(open.id)?.answer != open.exchange.reply { answered = nil }
        self.places = places
    }

    /// The question `id` answered, in the place of the answer open before. Its answer; nil where it is asked no longer.
    func answer(_ id: String) -> AssistantAnswer? {
        guard let question = question(id) else { return nil }
        var exchange = AssistantExchange(id: UUID().uuidString, question: question.question, scope: scope)
        exchange.reply = question.answer
        answered = Answered(id: id, exchange: exchange, text: question.text)
        return question.answer
    }

    /// «Все вопросы».
    func close() { answered = nil }
}
