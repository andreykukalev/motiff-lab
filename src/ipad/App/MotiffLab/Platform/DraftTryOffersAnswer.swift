import Foundation

/// `drafts.tryOffers` (`Facade/DraftTryOffersRequest`): what «Изменить пробу» can do with a row of the draft, each change over
/// the others the row has. Nothing but `reason` where nothing of it can be changed.
struct DraftTryOffersAnswer: Decodable, Equatable, Sendable {
    /// A pattern or a rhythm, named as `drafts.try` takes it.
    struct Change: Decodable, Equatable, Sendable {
        let change: String
        let chosen: Bool
        /// Why the notes cannot take it, in words; nil when they can.
        let reason: String?
        /// The numbers of the first and last bar it would have, for a rhythm that makes them more or fewer.
        let bars: [Int]?
    }

    struct Switch: Decodable, Equatable, Sendable {
        let on: Bool
        /// Why it cannot be switched; nil when it can.
        let reason: String?
    }

    struct Moved: Decodable, Equatable, Sendable {
        let by: Int
        /// Whether it goes one further down and up.
        let down: Bool
        let up: Bool
        /// The try's key by name; nil where the piece states none.
        let key: String?
    }

    struct Offers: Equatable, Sendable {
        let patterns: [Change]
        let rhythms: [Change]
        /// What the chosen rhythm did to the notes, in words; nil as written.
        let explanation: String?
        /// The other meter chosen, and those there are to choose from, the likeliest first.
        let meter: [Int]?
        let meters: [[Int]]
        let rhythmOnly: Switch
        let ornaments: Switch
        let octave: Moved
        let semitones: Moved
    }

    let variant: String
    /// Why nothing of the row can be changed, in words; then `offers` is nil.
    let reason: String?
    let offers: Offers?

    private enum CodingKeys: String, CodingKey {
        case variant, reason, patterns, rhythms, explanation, meter, meters, rhythmOnly, ornaments, octave, semitones
    }

    init(from decoder: any Decoder) throws {
        let answer = try decoder.container(keyedBy: CodingKeys.self)
        variant = try answer.decode(String.self, forKey: .variant)
        reason = try answer.decodeIfPresent(String.self, forKey: .reason)
        offers = reason != nil ? nil : Offers(
            patterns: try answer.decode([Change].self, forKey: .patterns),
            rhythms: try answer.decode([Change].self, forKey: .rhythms),
            explanation: try answer.decodeIfPresent(String.self, forKey: .explanation),
            meter: try answer.decodeIfPresent([Int].self, forKey: .meter),
            meters: try answer.decode([[Int]].self, forKey: .meters),
            rhythmOnly: try answer.decode(Switch.self, forKey: .rhythmOnly),
            ornaments: try answer.decode(Switch.self, forKey: .ornaments),
            octave: try answer.decode(Moved.self, forKey: .octave),
            semitones: try answer.decode(Moved.self, forKey: .semitones)
        )
    }
}
