import Foundation

/// `recording.hints` (piece 0; brief 4.13.11): the four hints to a stretch of a recording, worked out from the notes the iPad heard in it.
/// Every one is a guess and says so in its words; one with nothing to say is nil. Keys go by their MIDI numbers, as they are to press now.
struct RecordingHintsAnswer: Decodable, Equatable, Sendable {
    /// «Где играют»: where on the keyboard to look.
    struct Region: Decodable, Equatable, Sendable {
        let text: String
        let why: String
        let low: Int
        let high: Int
    }

    /// «Первый звук»: the keys struck first, from the lowest.
    struct First: Decodable, Equatable, Sendable {
        let text: String
        let why: String
        let keys: [Int]
    }

    /// «Клавиши и дом»: the pitch classes heard and the one they lean to.
    struct Home: Decodable, Equatable, Sendable {
        /// One of the two homes the musician may choose from where the ear cannot tell.
        struct Choice: Decodable, Equatable, Identifiable, Sendable {
            /// What the request takes: a pitch class of the recording's own pitch, however the sound is moved.
            let home: Int
            let name: String
            let chosen: Bool

            var id: Int { home }
        }

        let text: String
        let why: String
        let classes: [Int]
        /// A pitch class; nil while it is unclear.
        let home: Int?
        let choices: [Choice]
    }

    /// «Бас и аккорды»: where the bass changes, in time order.
    struct Bass: Decodable, Equatable, Sendable {
        struct Place: Decodable, Equatable, Identifiable, Sendable {
            let startMs: Int
            let key: Int
            let name: String
            /// The chord over it, in a sentence.
            let chord: String
            /// The keys heard that belong to the chord.
            let keys: [Int]

            var id: Int { startMs }
        }

        let text: String
        let why: String
        let places: [Place]
    }

    /// The names of the twelve pitch classes from C, as the hints write them.
    let names: [String]
    let region: Region?
    let first: First?
    let home: Home?
    let bass: Bass?
}
