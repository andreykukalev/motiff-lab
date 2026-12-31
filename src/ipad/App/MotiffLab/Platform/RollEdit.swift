import Foundation

/// The step the notes on the lanes are changed by (canvas B-31, «шаг сетки»), in ticks.
enum RollStep: Int, CaseIterable, Sendable {
    case eighths = 240, sixteenths = 120, thirtySeconds = 60, triplets = 160
}

/// The lanes' notes being changed by hand (`fall-edit.ts`, LaneEdit): what their page shows of it, and who hears what the finger asks.
struct RollEdit {
    /// What the finger asks: another note chosen, or none; the chosen one put elsewhere.
    enum Asked: Equatable {
        case pick(String?)
        case change(RollAnswer.Placed)
    }

    var step: RollStep
    var selected: String?
    var changed: [DraftTryNotesAnswer.Changed]
    /// What stands before the name of the note that was written: «написано».
    let written: String
    /// A change asked for is on its way: the note stays where the finger left it.
    var waits = false
    let heard: @MainActor (Asked) -> Void

    /// The page's argument; `names` are the keys' names by their pitch.
    func argument(names: [String]) -> [String: Any] {
        let changed: [[String: Any]] = changed.map { one in
            let was = one.was.map { ["pitch": $0.pitch, "onset": $0.onset, "length": $0.length, "name": $0.name] as [String: Any] }
            return ["id": one.id, "was": was ?? NSNull()]
        }
        return ["step": step.rawValue, "selected": selected ?? NSNull(), "changed": changed, "names": names, "written": written, "waits": waits]
    }
}

extension RollAnswer {
    /// A note where it stands, in ticks.
    struct Placed: Equatable, Sendable {
        let id: String
        var pitch: Int
        var onset: Int
        var length: Int

        var end: Int { onset + length }

        /// How long it is as a share of a whole note: «1/16», «3/8».
        var value: String {
            var (rest, whole) = (length, RollAnswer.whole)
            while rest != 0 { (whole, rest) = (rest, whole % rest) }
            return whole == RollAnswer.whole ? String(length / whole) : "\(length / whole)/\(RollAnswer.whole / whole)"
        }

        /// It a semitone, a step earlier or later, or a step longer or shorter; nil where the keyboard or the music, `end` long, has no room.
        func moved(pitch by: Int = 0, onset: Int = 0, length: Int = 0, in end: Int) -> Placed? {
            var moved = self
            moved.pitch += by
            moved.onset += onset
            moved.length += length
            let fits = RollAnswer.piano.contains(moved.pitch) && moved.onset >= 0 && moved.length > 0 && moved.end <= max(end, self.end)
            return fits ? moved : nil
        }
    }

    /// A whole note, in ticks.
    private static let whole = 1920
    /// The keys of a piano.
    static let piano = 21...108

    /// The notes from the first, the lowest of those together first.
    var placed: [Placed] {
        ids.indices.compactMap { index in
            let at = index * Self.noteFields
            guard at + Self.noteFields <= notes.count else { return nil }
            return Placed(id: ids[index], pitch: notes[at + 2], onset: notes[at], length: notes[at + 1])
        }
        .sorted { ($0.onset, $0.pitch) < ($1.onset, $1.pitch) }
    }

    /// The keys' names by their pitch, without the octave, as the first key's notes are written.
    var keyNames: [String] { names.shortRows.first ?? [] }

    /// A note's name as the score writes it, or on a key it was just put on, as the key's.
    func name(of note: Placed) -> String {
        if let index = ids.firstIndex(of: note.id), names.short.indices.contains(index), notes.indices.contains(index * Self.noteFields + 2),
           notes[index * Self.noteFields + 2] == note.pitch {
            return names.short[index]
        }
        return keyNames.indices.contains(note.pitch) ? keyNames[note.pitch] : ""
    }
}
