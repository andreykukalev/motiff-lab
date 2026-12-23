import Foundation

/// What the musician does with an observation's card: writes it to their observations, leaves it, or takes either back.
/// The observations are their record's and the cards their conversations'; this holds what the last touch of each came to.
/// Nobody but the musician calls it: no answer, question or closing of the panel writes anything.
@MainActor
final class AssistantObservationCards: ObservableObject {
    /// Why a touch of a card did nothing.
    enum Problem: Equatable {
        case notWritten
        /// The musician has changed the observation in the library since.
        case changedSince
        case notTakenBack
    }

    /// A touch that did nothing: each its own, so the same problem met again is said again.
    struct Failure: Identifiable {
        let id = UUID()
        let problem: Problem
    }

    /// The cards whose touch is being carried out.
    @Published private(set) var busy: Set<String> = []
    /// Why the last touch of a card did nothing, by the card.
    @Published private(set) var failures: [String: Failure] = [:]

    private let conversations: AssistantConversations
    private let record: @MainActor () -> ObservationsRecord

    init(conversations: AssistantConversations, record: @escaping @MainActor () -> ObservationsRecord) {
        self.conversations = conversations
        self.record = record
    }

    /// The words corrected and not written yet, kept with the card.
    func keep(_ words: String, on id: String) {
        guard !busy.contains(id), var offer = offered(id), offer.text != words else { return }
        offer.text = words
        conversations.put(offer)
    }

    /// «Записать»: the words as they are in the field, once.
    func write(_ words: String, on id: String) async {
        await carryOut(id) { offer in
            guard offer.state == .offered else { return nil }
            guard let written = await record().add(words)?.added else {
                offer.text = words
                return .notWritten
            }
            offer = AssistantObservationOffer(id: id, text: written.text, state: .written(id: written.id))
            return nil
        }
    }

    /// «Не надо»: nothing is written.
    func decline(_ words: String, on id: String) {
        guard !busy.contains(id), offered(id) != nil else { return }
        failures[id] = nil
        conversations.put(AssistantObservationOffer(id: id, text: words, state: .declined))
    }

    /// «Вернуть как было»: the card as it was before «Записать» or «Не надо», and what was written is gone from the
    /// observations; one the musician has changed there since stays (E-observations-11).
    func takeBack(_ id: String) async {
        await carryOut(id) { offer in
            if case .written(let written) = offer.state, let problem = await delete(written, of: offer.text) { return problem }
            offer.state = .offered
            return nil
        }
    }

    /// Why the observation `id` stays where it is; nil once it is gone, by hand too.
    private func delete(_ id: String, of text: String) async -> Problem? {
        guard let here = await record().observations() else { return .notTakenBack }
        guard let observation = here.observations.first(where: { $0.id == id }) else { return nil }
        guard observation.text == text else { return .changedSince }
        return await record().delete(id) == nil ? .notTakenBack : nil
    }

    private func offered(_ id: String) -> AssistantObservationOffer? {
        conversations.observation(id).flatMap { $0.state == .offered ? $0 : nil }
    }

    /// One touch of a card at a time (`touch` answers why it did nothing): a second one meanwhile is not taken.
    private func carryOut(_ id: String, _ touch: @MainActor (inout AssistantObservationOffer) async -> Problem?) async {
        guard !busy.contains(id), var offer = conversations.observation(id) else { return }
        busy.insert(id)
        defer { busy.remove(id) }
        failures[id] = await touch(&offer).map(Failure.init)
        conversations.put(offer)
    }
}
