import Foundation

/// The musician's decision on the drafts of the notes an answer offers (brief 4.14.4; #582 item 17.3): Accept, which has
/// music-core make the draft again as corrections, its Undo, and Cancel; each is kept with the draft's conversation.
@MainActor
final class AssistantNoteDrafts {
    /// What music-core does with a draft on the piece's notes (`CheckModel.acceptAssistantDraft`, `undoAssistantDraft`),
    /// and why not, in its words; nil when it did. The piece's screen gives it, as the notes are its own.
    struct Corrections {
        let accept: (_ request: String?) async -> String?
        let undo: (_ firstBar: Int?) async -> String?
    }

    private let conversations: AssistantConversations
    private let corrections: Corrections
    private var busy = false

    init(conversations: AssistantConversations, corrections: Corrections) {
        self.conversations = conversations
        self.corrections = corrections
    }

    /// Accept on a draft: music-core makes it again from its call and adds it as corrections; the draft says it is
    /// accepted, or why it could not be. True when it was.
    @discardableResult
    func accept(_ draft: AssistantDraftOffer) async -> Bool {
        guard !busy else { return false }
        busy = true
        defer { busy = false }
        let refusal = await corrections.accept(draft.acceptRequest?.text)
        guard refusal == nil else {
            conversations.decide(draft.id, .proposed, problem: refusal)
            return false
        }
        // One draft of a question is accepted: the others offered with it go.
        for other in beside(draft) where other.state == .proposed { conversations.decide(other.id, .cancelled) }
        conversations.decide(draft.id, .accepted)
        return true
    }

    /// Undo on an accepted draft: the whole draft goes at once (`corrections.undoDraft`), while no other correction came
    /// after it, and it is offered again.
    func undo(_ draft: AssistantDraftOffer) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let refusal = await corrections.undo(draft.firstBar)
        conversations.decide(draft.id, refusal == nil ? .proposed : .accepted, problem: refusal)
    }

    func cancel(_ draft: AssistantDraftOffer) {
        conversations.decide(draft.id, .cancelled)
    }

    /// The other drafts offered with this one: those of its exchange.
    private func beside(_ draft: AssistantDraftOffer) -> [AssistantDraftOffer] {
        let exchanges = conversations.chats.flatMap(\.exchanges)
        return exchanges.first { $0.drafts?.contains { $0.id == draft.id } ?? false }?.drafts?.filter { $0.id != draft.id } ?? []
    }
}
