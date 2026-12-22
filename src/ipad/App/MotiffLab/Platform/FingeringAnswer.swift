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
/// each way that came out differently («Меньше перемещений», «По позициям», «По фразам»), with its trade-off line and its
/// facts; the notes the ways finger differently; and the honesty lines (who chose them for which hand, the hands worked
/// out by the app). Worked out each time, never saved; music-core's words in the player's language.
struct FingeringAnswer: Decodable, Equatable, Sendable {
    /// A note's finger in a way: 1 (thumb) to 5, its hand, whether it is the player's own, and whether the digit is
    /// written there (`key`, brief 4.10.22: only at the way's points, where a hand starts, shifts, passes the thumb,
    /// crosses over or stretches).
    struct Finger: Decodable, Equatable, Sendable {
        let noteId: String
        let finger: Int
        let hand: String
        let own: Bool
        let key: Bool
    }

    /// One way: its strategy ("fewerShifts", "positions", "phrases"), the others that came out the same, its trade-off
    /// line as the screen shows it («…(в 2–3)») and as VoiceOver says it («…(в тактах 2–3)»), its fingers and its facts.
    struct Way: Decodable, Equatable, Sendable {
        let strategy: String
        let same: [String]
        let summary: String
        let summarySpoken: String
        let fingers: [Finger]
        let facts: [PlacedFact]
    }

    let handSize: String
    let handsInferred: Bool
    /// «Подобрано приложением для руки среднего размера».
    let basis: String
    /// «Руки определены приложением, проверьте», or nil where the score writes them.
    let handsNote: String?
    let strategies: [Way]
    /// The notes the ways answered give different fingers.
    let differ: [String]
    /// Notes of a chord of more than five keys in a hand, which have no finger.
    let unfingered: [String]
    /// Whether the musician has marked phrases of their own: without them the way «По фразам» is not worked out, and
    /// the panel says so with the way to mark one.
    let ownPhrases: Bool
}

/// A note's finger as the facade takes it ("fixed", "fingers": {"noteId", "finger"}).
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
