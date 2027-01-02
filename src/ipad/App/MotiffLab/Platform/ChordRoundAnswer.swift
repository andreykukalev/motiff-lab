import Foundation

/// `playback.chords` («Аккорды по кругу», 2.0 stage 3, brief 4.4.15; music-core's `ChordRound`): the bars of a stretch
/// with the chord each sounds in the round, and whether any does. A bar with no chord is silent; a chord too unsure to
/// name has no name and stays silent too; music-core alone decides which, and names the chords.
struct ChordRoundAnswer: Decodable, Equatable, Sendable {
    struct Bar: Decodable, Equatable, Sendable, Identifiable {
        enum State: String, Decodable, Sendable {
            /// The bar's chord sounds.
            case chord
            /// The bar holds no chord.
            case silent
            /// The bar's chord has no name, so it does not sound.
            case unnamed
        }

        enum Function: String, Decodable, Sendable {
            case tonic, subdominant, dominant, none
        }

        /// The bar's printed number.
        let bar: Int
        let onset: Double
        let end: Double
        let state: State
        /// «Am»; empty unless the chord sounds.
        let symbol: String
        /// The chord in words, «ля минор», as VoiceOver reads it; empty unless it sounds, and for a kind with no words.
        let name: String
        /// What the chord does in the key round it, as the app reads it; `none` where that is not clear.
        var function = Function.none
        /// The musician said the chord, the app did not read it.
        var own = false

        var id: Double { onset }
    }

    let bars: [Bar]
    /// Whether any bar's chord sounds: without one the round is not offered.
    let sounds: Bool

    /// `playback.chords`' fields: the stretch, the key shown (`semitones` from the written notes, so the chords are
    /// named in the key the notes are shown and sound in) and the language of the names.
    static func fields(_ stretch: Range<Double>, semitones: Int, language: String) -> [String: Any] {
        KeyChoice.fields(["span": span(stretch), "language": language], moved: semitones)
    }

    /// A stretch as the call's and `playback`'s "span" take it, in whole ticks.
    static func span(_ stretch: Range<Double>) -> [String: Int] {
        ["onset": Int(stretch.lowerBound), "end": Int(stretch.upperBound)]
    }
}
