import Foundation

/// A change of the highlights by the stylus' fill (finding 31, #1303), by value: the highlights it takes away
/// and the ones it lays, each by its span, colour and notes, never by id, since music-core gives a highlight laid again a
/// new id. `Marks/HighlightPaint` works it out and finds the ids of what it takes; the pen keeps it in the step of its
/// history it belongs to (InkStep, v1.4 i-5), so its Undo lays back what was taken (`reversed`) and its Redo does it again.
struct Recolouring: Equatable, Sendable {
    /// A highlight by value: its span in ticks, its ink by the project file's name and the notes it names.
    struct Highlight: Equatable, Sendable {
        var onset: Double
        var end: Double
        var colour: String
        var notes: [String] = []

        /// As the pen's journal keeps it.
        var fields: [String: Any] { ["onset": onset, "end": end, "colour": colour, "notes": notes] }

        init(onset: Double, end: Double, colour: String, notes: [String] = []) {
            self.onset = onset
            self.end = end
            self.colour = colour
            self.notes = notes
        }

        init?(_ value: Any) {
            guard let fields = value as? [String: Any], let onset = fields["onset"] as? Double, let end = fields["end"] as? Double,
                  let colour = fields["colour"] as? String else { return nil }
            self.init(onset: onset, end: end, colour: colour, notes: fields["notes"] as? [String] ?? [])
        }
    }

    /// The highlights taken away, then the ones laid.
    var taken: [Highlight] = []
    var laid: [Highlight] = []

    init(taken: [Highlight] = [], laid: [Highlight] = []) {
        self.taken = taken
        self.laid = laid
    }

    /// As the pen's journal has it (`fields`); none for anything else.
    init(_ value: Any?) {
        let fields = value as? [String: Any]
        let list = { (name: String) in (fields?[name] as? [Any] ?? []).compactMap { Highlight($0) } }
        self.init(taken: list("taken"), laid: list("laid"))
    }

    var fields: [String: Any] { ["taken": taken.map(\.fields), "laid": laid.map(\.fields)] }

    var isEmpty: Bool { taken.isEmpty && laid.isEmpty }

    /// The change that takes this one back: what it laid goes, what it took comes back as it was.
    var reversed: Recolouring { Recolouring(taken: laid, laid: taken) }
}
