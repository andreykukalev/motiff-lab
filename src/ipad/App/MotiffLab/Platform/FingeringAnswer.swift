import Foundation

/// A fact the engine states about what it worked out, in the piece's language, with the places it names (music-core's
/// `PlacedFact`): how a guitar version was made (`guitar.view`, v1.9 и-3) and how a fingering was chosen
/// (`fingering.suggest`, v1.10). Inferred: the engine's, never the notes'.
struct PlacedFact: Decodable, Equatable, Sendable {
    /// A place a fact names: its label, its span in ticks and the piece's notes there.
    struct Place: Decodable, Equatable, Sendable {
        let label: String
        let onset: Double
        let end: Double
        let noteIds: [String]
    }

    let id: String
    /// What the screen shows: a fingering fact names a bar in numerals («…в 4.», kit «Такты числами»).
    let text: String
    /// The same for VoiceOver, with the bar in words («…в такте 4.»); nil where music-core answers one text (the guitar's).
    var spoken: String?
    var places: [Place] = []
}

/// `fingering.suggest` (ADR 0039, facade contract 17, v1.10): the fingers the app suggests for a passage, both hands, by
/// each way that came out differently («Меньше перемещений», «Больше перемещений», by phrases), with its facts. Worked out
/// each time, never saved. What else music-core answers (a trade-off line, who chose the fingers) no screen shows.
struct FingeringAnswer: Decodable, Equatable, Sendable {
    /// A note's finger in a way: 1 (thumb) to 5, and whether the digit is
    /// written there (`key`, brief 4.10.22: only at the way's points, where a hand starts, shifts, passes the thumb,
    /// crosses over or stretches).
    struct Finger: Decodable, Equatable, Sendable {
        let noteId: String
        let finger: Int
        let key: Bool
    }

    /// One way: its strategy ("fewerShifts", "positions", "phrases"), its fingers and its facts.
    struct Way: Decodable, Equatable, Sendable {
        let strategy: String
        let fingers: [Finger]
        let facts: [PlacedFact]
    }

    let strategies: [Way]
    /// Notes of a chord of more than five keys in a hand, which have no finger.
    let unfingered: [String]
}

/// A note's finger as the facade takes it ("fingers": {"noteId", "finger"}).
struct FingerPick: Equatable, Sendable {
    let noteId: String
    let finger: Int

    var fields: [String: Any] { ["noteId": noteId, "finger": finger] }
}

/// «Моя рука» (the fingering spec, item 7): the hand the suggestion is worked out for, a choice of this iPad kept in its
/// preferences, «Средняя» until the player chooses; `fingering.suggest`'s "handSize".
enum HandSize: String, CaseIterable, Sendable {
    case small, medium, large

    /// Where this iPad keeps it.
    static let key = "motiff.hand"

    /// The hand kept on this iPad; «Средняя» when none was chosen or what is kept is no size.
    static func saved(in defaults: UserDefaults = .standard) -> HandSize {
        defaults.string(forKey: key).flatMap(HandSize.init(rawValue:)) ?? .medium
    }

    /// Kept on this iPad for every piece.
    func keep(in defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: Self.key)
    }
}
