import Foundation

/// The piece's notes in the order a reader meets them, for choosing one without a touch of the sheet: VoiceOver's
/// element «Нота» of the fingers' row steps along them (kit «Полка»: no action is a gesture alone; review of #1081).
/// Read from music-core's roll answer (`roll`): each note's id, onset and pitch, and its name as music-core spells it.
/// Which note is picked is not here (`FingeringModel.picked`).
struct FingerNotes: Equatable, Sendable {
    struct Note: Equatable, Sendable {
        let id: String
        let onset: Double
        let pitch: Int
        let name: String
    }

    /// By onset, and at one onset from the lowest note up.
    let notes: [Note]

    init(_ notes: [Note] = []) {
        self.notes = notes.sorted { ($0.onset, $0.pitch) < ($1.onset, $1.pitch) }
    }

    init(roll: RollAnswer) {
        self.init(roll.ids.enumerated().compactMap { index, id in
            let at = index * RollAnswer.noteFields
            guard at + RollAnswer.noteFields <= roll.notes.count, index < roll.names.notes.count else { return nil }
            return Note(id: id, onset: Double(roll.notes[at]), pitch: roll.notes[at + 2], name: roll.names.notes[index])
        })
    }

    func note(_ id: String?) -> Note? {
        id.flatMap { id in notes.first { $0.id == id } }
    }

    /// The next note (`forward`) or the one before `from` that `takes` a digit; from no note, the first such at or
    /// after `tick` (the chosen place's start). Nil where there is none that way: the piece's end or its start.
    func step(from: String?, forward: Bool, at tick: Double, takes: (Note) -> Bool = { _ in true }) -> Note? {
        guard let index = from.flatMap({ id in notes.firstIndex { $0.id == id } }) else {
            return notes.first { $0.onset >= tick && takes($0) }
        }
        let way = forward ? notes[(index + 1)...].first(where: takes) : notes[..<index].last(where: takes)
        return way
    }
}
