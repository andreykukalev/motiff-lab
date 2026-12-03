import Foundation

/// What «Гриф» shows (version 1.9, и-2; UX «Гитара в приложении» 3а, the mockup g3-fretboard): the guitar version's
/// instrument and capo, and its notes on their strings and frets as music-core placed them (`guitar.view` "notes"): those
/// of the selection, and those sounding at the playhead, lit. A place played by several notes shows once. Worked out from
/// the answer, the selection and the playhead alone, so it follows playback, a scrub and a new selection as they come.
struct Fretboard: Equatable {
    /// A place on the fretboard with the notes it stands for.
    struct Spot: Equatable {
        let position: GuitarViewAnswer.Position
        /// Sounding at the playhead: lit in the accent (the pointing colour), and a tap selects its notes.
        let lit: Bool
        /// The piece's notes it stands for: the ones sounding there while lit, else the selection's played there.
        let notes: [String]
    }

    /// The open strings, the 1st string (the highest) first.
    let tuning: [Int]
    /// The capo's fret from the nut, 0 for none; every fret a note or the player reads counts from it, as the tablature's.
    let capo: Int
    /// The frets drawn from the nut: the highest the version plays and a fret beyond, at least `least`, within the
    /// instrument's, so the board keeps its frets through playback.
    let frets: Int
    let spots: [Spot]
    /// The notes sounding at the playhead, in the voices heard, the highest string first.
    let sounding: [GuitarViewAnswer.Note]

    /// The fewest frets drawn: the twelfth's double dot always shows.
    static let least = 12

    /// The board for `answer` with the notes of `selection` (those picked, else the ones music-core says it holds) and
    /// those of the `voices` heard sounding at `tick`.
    init(_ answer: GuitarViewAnswer, selection: ScoreSelection?, at tick: Double, voices: GuitarVoices) {
        tuning = answer.instrument.tuning
        capo = answer.capo.fret
        let highest = answer.notes.map(\.fret).max() ?? 0
        frets = min(answer.instrument.frets, max(Self.least, capo + highest + 1))
        let selected = Set(selection.map { $0.picked ?? $0.noteIds } ?? [])
        sounding = answer.notes
            .filter { $0.onset <= tick && tick < $0.end && voices.holds($0.voice) }
            .sorted { $0.string < $1.string }
        let shown = answer.notes.filter { selected.contains($0.id) } + sounding
        var notes: [GuitarViewAnswer.Position: [String]] = [:]
        for note in shown where !(notes[note.position]?.contains(note.id) ?? false) {
            notes[note.position, default: []].append(note.id)
        }
        let lit = Dictionary(grouping: sounding, by: \.position).mapValues { $0.map(\.id) }
        spots = notes.keys
            .sorted { ($0.string, $0.fret) < ($1.string, $1.fret) }
            .map { Spot(position: $0, lit: lit[$0] != nil, notes: lit[$0] ?? notes[$0, default: []]) }
    }

    /// The fret from the nut a place is played at: its fret from the capo, and the capo.
    func fromNut(_ position: GuitarViewAnswer.Position) -> Int {
        capo + position.fret
    }

    /// The tuning as players write it, the lowest string first: "EADGBE".
    var tuningName: String {
        tuning.reversed().map(Self.name).joined()
    }

    /// A string's name at the board's edge, the 1st string's in lower case when the last has its name ("e" over "E").
    func stringName(_ string: Int) -> String {
        let name = Self.name(tuning[string - 1])
        return string == 1 && tuning.count > 1 && Self.name(tuning[tuning.count - 1]) == name ? name.lowercased() : name
    }

    /// The letter of an open string's pitch.
    private static func name(_ pitch: Int) -> String {
        ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"][((pitch % 12) + 12) % 12]
    }
}

/// The words «Гриф» says, in the interface's language.
extension Fretboard {
    /// The head after the name: the selection's bars and how many places it shows, then the tuning and the capo.
    func place(selection: ScoreSelection?, _ text: UIText) -> String {
        let capoText = capo > 0
            ? text.format("fretboard.tuningCapo", tuningName, String(capo))
            : text.format("fretboard.tuning", tuningName)
        guard let selection else { return capoText }
        return [barsText(selection.firstBar, selection.lastBar, text), text.count("fretboard.positions", spots.count), capoText]
            .joined(separator: " · ")
    }

    /// The line under the board: what sounds and where, and for one note the other places it could take; without a note
    /// sounding, how the board is read.
    func line(_ text: UIText) -> String {
        guard let first = sounding.first else { return text["fretboard.hint"] }
        guard sounding.count == 1 else {
            return text.format("fretboard.soundTogether", sounding.map { Self.words($0.position, text) }.joined(separator: "; "))
        }
        let here = Self.words(first.position, text)
        guard !first.alternatives.isEmpty else { return text.format("fretboard.sounds", here) }
        return text.format("fretboard.soundsAlso", here, first.alternatives.map { Self.words($0, text) }.joined(separator: "; "))
    }

    /// "string 2, fret 1", or "string 1, open", the fret counted from the capo.
    static func words(_ position: GuitarViewAnswer.Position, _ text: UIText) -> String {
        position.fret == 0
            ? text.format("fretboard.open", String(position.string))
            : text.format("fretboard.at", String(position.string), String(position.fret))
    }
}
