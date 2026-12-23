import Foundation

/// An observation the musician asked to remember («Запомни это»; ADR 0045, section 7; canvas B-24h), on a card under the
/// answer: their own words as the assistant tidied them (music-core's `observation.offer`), to correct and to write or
/// not. It is kept with its conversation; nothing is written until they say so (`AssistantObservationCards`).
struct AssistantObservationOffer: Codable, Equatable, Sendable, Identifiable {
    enum State: Codable, Equatable, Sendable {
        case offered
        case declined
        /// Written, as the observation `id` of the library.
        case written(id: String)
    }

    var id: String
    /// The words in the field; once written, those written.
    var text: String
    var state = State.offered

    /// What the question's tool calls put on a card, each text once.
    static func offers(in chat: AssistantChat) -> [AssistantObservationOffer] {
        var texts: [String] = []
        for result in chat.resultsInQuestion where result.content["kind"]?.string == "offer" {
            guard let text = result.content["action"]?["text"]?.string, !texts.contains(text) else { continue }
            texts.append(text)
        }
        return texts.map { AssistantObservationOffer(id: UUID().uuidString, text: $0) }
    }
}
