import Foundation

/// A margin note (facade `marks`, 0018 section 5): the player's words about some bars.
struct MarginNote: Identifiable, Equatable, Sendable {
    var id: String
    var onset: Double
    var end: Double
    var firstBar: Int
    var lastBar: Int
    /// Where it is, as VoiceOver says it: «с такта 4, доли 3, по такт 8».
    var addressSpoken: String
    var text: String
    var createdAt: String

    var span: Range<Double> { onset..<max(end, onset) }
}

/// A margin note with its number in the piece, as its sign has it.
struct NumberedNote: Identifiable, Equatable {
    let number: Int
    let note: MarginNote
    var id: String { note.id }

    /// «Заметка 2, такт 7: …», as VoiceOver names it.
    func spoken(_ text: UIText) -> String {
        text.format("margin.markerLabel", String(number), note.addressSpoken, MarksShelf.firstWords(note.text))
    }
}

/// A highlight: a translucent band in an ink behind the staves of some bars.
struct HighlightMark: Identifiable, Equatable, Sendable {
    var id: String
    var onset: Double
    var end: Double
    var firstBar: Int
    var lastBar: Int
    /// Its colour by the project file's name (`HighlightInk`; an older file has "carmine" and "ochre" too).
    var colour: String
    /// The notes it names, as music-core keeps them (an older file's); none for what the pen colours.
    var notes: [String] = []
}

/// What the piece's marks hold beyond the ink's strokes, as music-core answers every mark call: the margin notes in score
/// order, the highlights, the numbers of the bars that carry ink, and the player's own fingers (v1.10).
struct MarksShelf: Equatable, Sendable {
    var notes: [MarginNote] = []
    var highlights: [HighlightMark] = []
    var inkBars: [Int] = []
    var inkCount = 0
    /// The player's own fingering (`Marks.Fingering`): each note's finger, 1 to 5, by its id.
    var fingers: [String: Int] = [:]

    init() {}

    init(object: [String: Any]) {
        func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue }
        func place(_ entry: [String: Any]) -> (onset: Double, end: Double, first: Int, last: Int)? {
            let span = entry["span"] as? [String: Any]
            let bars = entry["bars"] as? [String: Any]
            guard let onset = number(span?["onset"]), let end = number(span?["end"]) else { return nil }
            return (onset, end, Int(number(bars?["first"]) ?? 0), Int(number(bars?["last"]) ?? 0))
        }
        notes = (object["notes"] as? [[String: Any]] ?? []).compactMap { entry in
            guard let id = entry["id"] as? String, let at = place(entry) else { return nil }
            return MarginNote(id: id, onset: at.onset, end: at.end, firstBar: at.first, lastBar: at.last,
                              addressSpoken: entry["addressSpoken"] as? String ?? "", text: entry["text"] as? String ?? "", createdAt: entry["createdAt"] as? String ?? "")
        }
        .sorted { $0.onset != $1.onset ? $0.onset < $1.onset : $0.createdAt < $1.createdAt }
        highlights = (object["highlights"] as? [[String: Any]] ?? []).compactMap { entry in
            guard let id = entry["id"] as? String, let at = place(entry) else { return nil }
            return HighlightMark(
                id: id, onset: at.onset, end: at.end, firstBar: at.first, lastBar: at.last,
                colour: entry["colour"] as? String ?? "amber", notes: entry["notes"] as? [String] ?? []
            )
        }
        for entry in object["fingering"] as? [[String: Any]] ?? [] {
            if let id = entry["noteId"] as? String, let finger = number(entry["finger"]) { fingers[id] = Int(finger) }
        }
        let ink = object["ink"] as? [[String: Any]] ?? []
        inkCount = ink.count
        inkBars = Set(ink.compactMap { number($0["barNumber"]).map(Int.init) }).sorted()
    }

    /// The notes with their numbers beside their bars, from 1 in score order; `open` among them while it is new, with "" for its id,
    /// after those that begin where it does.
    func numbered(with open: NoteDesk.Draft? = nil) -> [NumberedNote] {
        var all = notes
        if let open, open.id == nil {
            let new = MarginNote(id: "", onset: open.span.lowerBound, end: open.span.upperBound, firstBar: 0, lastBar: 0, addressSpoken: "", text: open.text, createdAt: "")
            all.insert(new, at: all.firstIndex { $0.onset > new.onset } ?? all.endIndex)
        }
        return all.enumerated().map { NumberedNote(number: $0.offset + 1, note: $0.element) }
    }

    /// The runs of consecutive bars that carry ink, as the Notes tab lists them: "Ink, bars 9–12".
    var inkRuns: [ClosedRange<Int>] {
        var runs: [ClosedRange<Int>] = []
        for bar in inkBars {
            if let last = runs.last, last.upperBound + 1 == bar {
                runs[runs.count - 1] = last.lowerBound...bar
            } else {
                runs.append(bar...bar)
            }
        }
        return runs
    }

    var isEmpty: Bool { notes.isEmpty && highlights.isEmpty && inkCount == 0 }

    /// "The leap needs a lighter thumb…": a note's first words.
    static func firstWords(_ text: String, _ length: Int = 48) -> String {
        text.count <= length ? text : String(text.prefix(length)).trimmingCharacters(in: .whitespaces) + "…"
    }
}
