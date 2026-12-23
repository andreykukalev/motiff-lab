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

    /// The words a tool call puts on a card; nil for any other answer, and for a refusal.
    static func words(in answer: JSONValue) -> String? {
        answer["kind"]?.string == "offer" ? answer["action"]?["text"]?.string : nil
    }
}
