import Foundation

/// `playback.now` («Сыграть сразу», brief 4.7.9; music-core's `PlayNow`): what a place offers to play at once. music-core alone
/// takes the section, reads the chords and writes the bass.
struct PlayNowAnswer: Decodable, Equatable, Sendable {
    struct Place: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        /// It is the musician's own section, called `name`; "" for one with no name.
        let section: Bool
        let name: String

        var ticks: Range<Double> { onset..<max(end, onset) }
    }

    /// A chord the place is built on, as the app reads it or the musician said it.
    struct Chord: Decodable, Equatable, Sendable {
        let symbol: String
        /// In words, as VoiceOver reads it; "" for a kind the words do not name.
        let name: String
        /// The musician said it in a bar of the place.
        let own: Bool

        func spoken(_ text: UIText) -> String {
            let said = name.isEmpty ? symbol : name
            return own ? text.format("polkaPiece.chords.own.spoken", said) : said
        }
    }

    struct Bass: Decodable, Equatable, Sendable {
        enum Kind: String, Decodable, CaseIterable, Hashable, Sendable {
            case one, octave, fifth
        }

        let kind: Kind
        /// Its first bars, engraved alone.
        let mei: String
    }

    /// The place's beginning, and its bars.
    struct Melody: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        let first: Int
        let last: Int

        var ticks: Range<Double> { onset..<max(end, onset) }
        var bars: ClosedRange<Int> { first...max(first, last) }
    }

    let place: Place
    /// None where the place's chords are not read surely: only the melody is offered then.
    let chords: [Chord]
    let basses: [Bass]
    let melody: Melody

    /// The call's fields: `cursor` for a place the app took by itself, which gives way to the musician's own section there.
    static func fields(_ stretch: Range<Double>, cursor: Double?, semitones: Int, language: String) -> [String: Any] {
        var fields: [String: Any] = ["span": ChordRoundAnswer.span(stretch), "language": language]
        if let cursor { fields["at"] = Int(cursor) }
        return KeyChoice.fields(fields, moved: semitones)
    }
}

/// What «Сыграть сразу» sounds in place of the piece's notes (`playback` "of": "now"), or the piece's right hand alone.
enum PlayNowSound: Equatable, Sendable {
    case bass(PlayNowAnswer.Bass.Kind, Range<Double>)
    case chords(Range<Double>)
    case melody

    /// `playback`'s fields for it.
    var fields: [String: Any] {
        switch self {
        case .bass(let kind, let stretch): ["of": "now", "bass": kind.rawValue, "span": ChordRoundAnswer.span(stretch)]
        case .chords(let stretch): ["of": "now", "span": ChordRoundAnswer.span(stretch)]
        case .melody: ["hands": PlayerHands.right.rawValue]
        }
    }
}
