import Foundation

/// A question the app answers itself, with its answer (music-core's `assistant.ready`; docs/assistant-answer.md, «A ready
/// answer»): no model, no network and nothing sent.
struct AssistantReadyQuestion: Decodable, Equatable, Sendable, Identifiable {
    /// What an action under another answer asks it by («Где ещё в пьесе»): "place.sameHarmony".
    let id: String
    let question: String
    /// Offered among the ready questions; false for one asked only from under an answer.
    let listed: Bool
    /// The answer as the conversation keeps it, for a later question of the musician's own.
    let text: String
    let answer: AssistantAnswer
}

/// What `assistant.ready` answers.
struct AssistantReadyAnswer: Decodable, Sendable {
    let questions: [AssistantReadyQuestion]
}

/// The ready questions about the place chosen or the whole piece: the one owner of what is offered now. Music-core tells
/// only those it can answer there.
@MainActor
final class AssistantReadyQuestions: ObservableObject {
    /// What the questions are about, in the words an exchange keeps (`AssistantExchange.scope`).
    @Published private(set) var scope = ""
    @Published private var questions: [AssistantReadyQuestion] = []
    /// The readings begun so far.
    private var reading = 0

    var listed: [AssistantReadyQuestion] { questions.filter(\.listed) }

    func question(_ id: String) -> AssistantReadyQuestion? { questions.first { $0.id == id } }

    /// Reads them anew about `place` of `piece` (nil: the whole piece), off the main thread. Another reading begun meanwhile wins.
    func read(_ piece: Int32, about place: ScoreSelection?, scope: String) async {
        reading += 1
        let mine = reading
        let read: PieceCore.Answer<AssistantReadyAnswer> = await PieceCore(piece: piece).readyQuestions(about: place.map { $0.onset..<$0.end })
        guard mine == reading else { return }
        self.scope = scope
        questions = read.value?.questions ?? []
    }
}
