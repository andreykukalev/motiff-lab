import Foundation

/// «Гриф» for one guitar version (version 1.9, и-2; UX «Гитара в приложении» 3а, the mockup g3-fretboard): its instrument
/// and capo, the frets drawn, and its notes on their strings and frets as music-core placed them (`guitar.view` "notes").
/// Made once as the version shows (`GuitarViewModel.showing`); the selection's places are worked out once for each
/// selection, and for each position of the playhead only the notes sounding there are found (`at`). With «Пальцы» (v1.10)
/// each place shows the left hand's finger in place of its fret.
final class Fretboard {
    /// The open strings, the 1st string (the highest) first.
    let tuning: [Int]
    /// The capo's fret from the nut, 0 for none; every fret a note or the player reads counts from it, as the tablature's.
    let capo: Int
    /// The frets drawn from the nut: the highest the version plays and a fret beyond, at least `least`, within the
    /// instrument's, so the board keeps its frets through playback.
    let frets: Int
    /// «Пальцы» on (`GuitarChoice.fingers`, as `GuitarViewModel` made the board): the places show the fingers.
    let fingered: Bool
    /// The notes by their onsets, and the longest, so the notes sounding at a tick are looked for among a few.
    private let notes: [GuitarViewAnswer.Note]
    private let longest: Double
    /// The selection the places were last worked out for, and its notes' places, each with its notes.
    private var selected: (selection: ScoreSelection?, places: [GuitarViewAnswer.Position: Place]) = (nil, [:])

    /// A place the selection's notes are played at: the notes, and the finger they all take there (nil where they differ).
    private struct Place {
        let ids: [String]
        let finger: Int?
    }

    /// The fewest frets drawn: the twelfth's double dot always shows.
    static let least = 12

    /// The board for `answer`, its places showing the notes' fingers (music-core's "finger") with `fingers`.
    init(_ answer: GuitarViewAnswer, fingers: Bool = false) {
        tuning = answer.instrument.tuning
        capo = answer.capo.fret
        frets = min(answer.instrument.frets, max(Self.least, answer.capo.fret + (answer.notes.map(\.fret).max() ?? 0) + 1))
        notes = answer.notes.sorted { $0.onset < $1.onset }
        longest = answer.notes.map { $0.end - $0.onset }.max() ?? 0
        fingered = fingers
    }

    /// What the board shows at `tick`: the notes of `selection` (those picked, else the ones music-core says it holds),
    /// each place once, and those of the `voices` heard sounding at `tick`, lit. Records the selection's places, worked out
    /// again only for another selection.
    func at(_ tick: Double, selection: ScoreSelection?, voices: GuitarVoices) -> FretboardFrame {
        let places = self.places(of: selection)
        let sounding = self.sounding(at: tick, voices: voices)
        let lit = Dictionary(grouping: sounding, by: \.position).mapValues { $0.map(\.id) }
        let spots = Set(places.keys).union(lit.keys)
            .sorted { ($0.string, $0.fret) < ($1.string, $1.fret) }
            .map { position -> FretboardFrame.Spot in
                let sounds = lit[position]
                let notes = sounds ?? places[position]?.ids ?? []
                // While lit, the finger sounding there; else the one the selection's notes take there (E-fingering-17).
                let finger = sounds == nil ? places[position]?.finger : sounding.first(where: { $0.position == position })?.finger
                let shown = fingered ? finger : nil
                return FretboardFrame.Spot(position: position, lit: sounds != nil, notes: notes, finger: shown)
            }
        return FretboardFrame(tuning: tuning, capo: capo, frets: frets, spots: spots, sounding: sounding, fingered: fingered)
    }

    /// The places of the selection's notes, kept for the selection until another comes, each with the finger its notes
    /// take there: nil where the hand plays it with other fingers at other times (E-fingering-17).
    private func places(of selection: ScoreSelection?) -> [GuitarViewAnswer.Position: Place] {
        if selected.selection == selection { return selected.places }
        let ids = Set(selection.map { $0.picked ?? $0.noteIds } ?? [])
        var places: [GuitarViewAnswer.Position: Place] = [:]
        for note in notes where ids.contains(note.id) && !(places[note.position]?.ids.contains(note.id) ?? false) {
            let place = places[note.position]
            places[note.position] = Place(ids: (place?.ids ?? []) + [note.id], finger: place == nil || place?.finger == note.finger ? note.finger : nil)
        }
        selected = (selection, places)
        return places
    }

    /// The notes sounding at `tick` in the voices heard, the highest string first: among those struck since the longest
    /// note began.
    private func sounding(at tick: Double, voices: GuitarVoices) -> [GuitarViewAnswer.Note] {
        var after = notes.count
        var low = 0
        while low < after {
            let middle = (low + after) / 2
            if notes[middle].onset <= tick { low = middle + 1 } else { after = middle }
        }
        var found: [GuitarViewAnswer.Note] = []
        var index = after - 1
        while index >= 0, notes[index].onset >= tick - longest {
            let note = notes[index]
            if tick < note.end && voices.holds(note.voice) { found.append(note) }
            index -= 1
        }
        return found.sorted { ($0.string, $0.onset) < ($1.string, $1.onset) }
    }
}

/// What «Гриф» shows at one moment (`Fretboard.at`): the board, the places with the notes they stand for, and the notes
/// sounding. A value, so the canvas is drawn again only when it changes.
struct FretboardFrame: Equatable {
    /// A place on the fretboard with the notes it stands for.
    struct Spot: Equatable {
        let position: GuitarViewAnswer.Position
        /// Sounding at the playhead: lit in the accent (the pointing colour), and a tap selects its notes.
        let lit: Bool
        /// The piece's notes it stands for: the ones sounding there while lit, else the selection's played there.
        let notes: [String]
        /// The left hand's finger there with «Пальцы» (v1.10): the sounding note's while lit, else the one finger the
        /// selection's notes take there; nil without «Пальцы» or where they take different fingers.
        var finger: Int? = nil
    }

    let tuning: [Int]
    let capo: Int
    let frets: Int
    let spots: [Spot]
    /// The notes sounding at the playhead, in the voices heard, the highest string first.
    let sounding: [GuitarViewAnswer.Note]
    /// «Пальцы» on (v1.10): the places show the fingers, and the line names them.
    var fingered = false

    /// What a place's dot says: its fret from the capo (the tablature's number); with «Пальцы» its finger, 0 on an open
    /// string as on the staff, nothing where the selection's notes there take different fingers (E-fingering-17).
    func label(_ spot: Spot) -> String {
        guard fingered else { return String(spot.position.fret) }
        return spot.finger.map { String($0) } ?? ""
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

    /// What a tap on `spot` selects (E-guitar-11): a lit place's notes, in place of the selection there is («Выделение
    /// заменено · Вернуть» when there is one); nothing for no place, a place not lit, or the notes picked now.
    static func pick(_ spot: Spot?, selection: ScoreSelection?) -> (notes: [String], replaces: Bool)? {
        guard let spot, spot.lit, !spot.notes.isEmpty, selection?.picked != spot.notes else { return nil }
        return (spot.notes, selection != nil)
    }
}

/// The words «Гриф» says, in the interface's language.
extension FretboardFrame {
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
            return text.format("fretboard.soundTogether", sounding.map { named($0, text) }.joined(separator: "; "))
        }
        let here = named(first, text)
        guard !first.alternatives.isEmpty else { return text.format("fretboard.sounds", here) }
        return text.format("fretboard.soundsAlso", here, first.alternatives.map { Self.words($0, text) }.joined(separator: "; "))
    }

    /// A note sounding as the line names it: its place, and with «Пальцы» its finger where one presses the string
    /// ("string 2, fret 1, finger 1"), so VoiceOver says what the dots show.
    private func named(_ note: GuitarViewAnswer.Note, _ text: UIText) -> String {
        let place = Self.words(note.position, text)
        guard fingered, let finger = note.finger, finger > 0 else { return place }
        return text.format("fretboard.finger", place, String(finger))
    }

    /// "string 2, fret 1", or "string 1, open", the fret counted from the capo.
    static func words(_ position: GuitarViewAnswer.Position, _ text: UIText) -> String {
        position.fret == 0
            ? text.format("fretboard.open", String(position.string))
            : text.format("fretboard.at", String(position.string), String(position.fret))
    }
}
