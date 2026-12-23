import Foundation

/// The assistant in a draft's place (v1.2 step 8, ADR 0034 section 6; a conversation since v1.4): the place it is open on,
/// its conversation there, never kept, and the steps it proposes there, which only the player's «Принять» takes.
@MainActor
final class AssistantDraftTalk: ObservableObject {
    /// Its conversation; nil while closed. Closed, or open on another place, the question typed there and not sent goes.
    @Published private(set) var talk: AssistantInDraft? {
        didSet { if talk?.place != oldValue?.place { unsent = "" } }
    }
    @Published private(set) var phase = AssistantPhase.idle
    /// A question or a decision is on its way: one at a time.
    @Published private(set) var busy = false
    /// The question typed and not sent yet (r-1): kept here, since a rotation or Split View lays the draft's card out
    /// anew, and its field with it. Not observed: only the field made again reads it (`keepUnsent`).
    private(set) var unsent = ""

    private let consent: AssistantConsent

    init(consent: AssistantConsent) {
        self.consent = consent
    }

    /// «С ассистентом · Pro» on a place of the draft: the assistant opens there, empty, in `role` (the place assembler's
    /// unless said); whatever was open in another place goes.
    func open(on place: AssistantDraftPlace, role: String = AssistantDraftPlace.role) {
        guard talk?.place != place else { return }
        talk = AssistantInDraft(place: place, chat: Self.chat(role))
    }

    /// A new conversation in the place the assistant is open on, in `role` (a role chosen, or «Новый разговор»): the one
    /// before goes, as it is never kept. Nothing while a question is on its way.
    func start(role: String) {
        guard !busy, talk?.asking == nil, talk != nil else { return }
        talk?.chat = Self.chat(role)
    }

    func close() {
        talk = nil
    }

    /// Closed when the draft no longer offers it there (`offered`: the places of the draft as it is now where it is
    /// offered, each as the view names it): the place gone, or changed so that its label or what it offers is another (a
    /// new base, a variant moved out), so no conversation or proposal of a place as it was stays.
    func close(unlessOffered offered: [AssistantDraftPlace]) {
        guard let place = talk?.place, !offered.contains(place) else { return }
        talk = nil
    }

    /// The question typed and not sent yet in the place's field (r-1); empty once sent. Closed, it keeps nothing.
    func keepUnsent(_ typed: String) {
        unsent = talk == nil ? "" : typed
    }

    /// A question about the place the assistant is open on (`ask.place`), in its conversation's role, with the questions
    /// before it; its answer, with the steps it proposes, joins the conversation. One at a time.
    func ask(_ question: String, about ask: AssistantAsk) async {
        guard !busy, let asked = talk, asked.asking == nil else { return }
        busy = true
        talk?.asking = question
        defer {
            busy = false
            if talk?.chat.id == asked.chat.id { talk?.asking = nil }
        }
        let asker = AssistantAsker(consent: consent, step: { [weak self] in self?.phase = $0 })
        let (exchange, answer) = await asker.exchange(question, in: asked.chat, about: ask)
        // Closed, opened on another place or started anew meanwhile: the answer is not that conversation's.
        guard talk?.place == asked.place, talk?.chat.id == asked.chat.id else { return }
        talk?.chat.join(exchange, answer: answer)
    }

    /// Try again: the question that got no answer leaves the conversation, to be asked again; its words, or nil when it
    /// had an answer or one is on its way.
    func takeBack(_ failed: AssistantExchange) -> String? {
        guard !busy, failed.note != nil, talk?.chat.exchanges.contains(where: { $0.id == failed.id }) ?? false else { return nil }
        talk?.chat.exchanges.removeAll { $0.id == failed.id }
        return failed.question
    }

    /// «Принять» on a step proposed in the place: `take` keeps it (the screen's step on the draft, music-core's
    /// `drafts.accept`); then the proposal says so and the others of its question go, or it says why music-core did not
    /// take it; held (another step of the draft on its way), it stays as it was. True when it was kept.
    @discardableResult
    func accept(_ proposal: AssistantPlaceProposal, by take: () async -> DraftAcceptance) async -> Bool {
        guard !busy else { return false }
        busy = true
        defer { busy = false }
        switch await take() {
        case .held:
            return false
        case .refused(let problem):
            mark(proposal.id, .proposed, problem: problem)
            return false
        case .kept:
            break
        }
        let question = talk?.chat.exchanges.first { shown in shown.proposals?.contains { $0.id == proposal.id } ?? false }
        for other in question?.proposals ?? [] where other.id != proposal.id && other.state == .proposed {
            mark(other.id, .cancelled)
        }
        mark(proposal.id, .accepted)
        return true
    }

    /// «Отказаться» on a step proposed in the place: nothing changes but the proposal, which says so.
    func refuse(_ proposal: AssistantPlaceProposal) {
        mark(proposal.id, .cancelled)
    }

    private static func chat(_ role: String) -> AssistantChat {
        AssistantChat(id: UUID().uuidString, started: Date(), updated: Date(), role: role)
    }

    private func mark(_ proposal: String, _ state: AssistantDraftOffer.Decision, problem: String? = nil) {
        guard let exchanges = talk?.chat.exchanges,
              let shown = exchanges.firstIndex(where: { exchange in exchange.proposals?.contains { $0.id == proposal } ?? false }),
              let index = exchanges[shown].proposals?.firstIndex(where: { $0.id == proposal }) else { return }
        talk?.chat.exchanges[shown].proposals?[index].state = state
        talk?.chat.exchanges[shown].proposals?[index].problem = problem
    }
}
