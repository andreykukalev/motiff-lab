import Foundation

/// What an open hint marks on the keyboard under the recording's wave (canvas ZV-19 to ZV-24): keys lit, a region bracketed, the first
/// sound numbered and the home under its little house. Keys go by their MIDI numbers.
struct RecordingKeyMarks: Equatable, Sendable {
    /// The keys lit, and the pitch classes lit in every octave.
    private(set) var lit: Set<Int> = []
    private(set) var classes: Set<Int> = []
    private(set) var region: ClosedRange<Int>?
    private(set) var first: Set<Int> = []
    /// The home's pitch class.
    private(set) var home: Int?

    /// The keys that sound now, with no hint open.
    init(sounding: Set<Int>) {
        lit = sounding
    }

    /// The marks of a hint; with a bass's `chord` open its keys, else the basses alone. Nil where `answer` has no such hint.
    init?(_ kind: RecordingHints.Kind, of answer: RecordingHintsAnswer, chord: RecordingHintsAnswer.Bass.Place? = nil) {
        switch kind {
        case .region:
            guard let hint = answer.region, hint.low <= hint.high else { return nil }
            region = hint.low...hint.high
        case .first:
            guard let hint = answer.first else { return nil }
            first = Set(hint.keys)
            lit = first
        case .home:
            guard let hint = answer.home else { return nil }
            classes = Set(hint.classes)
            home = hint.home
        case .bass:
            guard let hint = answer.bass else { return nil }
            lit = Set(chord?.keys ?? hint.places.map(\.key))
        }
    }

    func lights(_ key: Int) -> Bool { lit.contains(key) || classes.contains(RecordingPianoRange.pitchClass(of: key)) }

    /// The home's key in every octave of the keyboard.
    func homes(in range: RecordingPianoRange) -> [Int] { (range.lowest...range.highest).filter { RecordingPianoRange.pitchClass(of: $0) == home } }

    /// The keys the keyboard must hold.
    var keys: [Int] { Array(lit) + (region.map { [$0.lowerBound, $0.upperBound] } ?? []) }
}
