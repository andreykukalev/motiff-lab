import Foundation

/// The circle of fifths for the selection, as music-core states it (facade `circle`, `KeyCircle`): the twelve places, the
/// key with how sure the reading is and the key that fits almost as well, the passage's chords on the sectors of their
/// roots, the notes outside the scale, the scale to hear and the lines that say what it shows. The app only places it
/// (`CircleDrawing` draws it).
struct KeyCircle: Equatable, Sendable {
    struct Sector: Equatable, Sendable {
        var position: Int
        var major: String
        var minor: String
        var signature: String
    }

    struct Chord: Equatable, Sendable {
        var number: Int
        var symbol: String
        var degree: String?
        var position: Int
        var minor: Bool
        var place: Fact.Place
        /// "tonic", "subdominant", "dominant" or "none": the dot's colour where the circle shows functions (Piece DNA).
        var function = "none"
        /// "E7: V7 in A minor, the dominant.", said when the chord is picked.
        var role = ""
    }

    var name: String
    /// "detected", "inferred" or "uncertain".
    var certainty: String
    var position: Int
    var minor: Bool
    var runnerUpPosition: Int?
    var runnerUpMinor: Bool
    var runnerUpNote: String?
    var sectors: [Sector]
    var neighbourPositions: [Int]
    var chords: [Chord]
    var outside: Fact.Place?
    var scale: [PlaybackNote]
    var lines: [String]
    /// How each of the twelve places stands from the key, by position: "tonic", "dominant", "subdominant", "near" or "far".
    var zones: [String]

    init?(answer: String) {
        guard let object = facadeObject(answer), object["error"] == nil, let circle = object["circle"] as? [String: Any] else { return nil }
        self.init(circle: circle)
    }

    /// A circle as the facade writes it, in the `circle` answer or in each section of `dna` (contract 8).
    init?(circle: [String: Any]) {
        guard let name = circle["name"] as? String, let position = circle["position"] as? Int else { return nil }
        func place(_ value: Any?) -> Fact.Place? {
            guard let place = value as? [String: Any], let onset = (place["onset"] as? NSNumber)?.doubleValue,
                  let end = (place["end"] as? NSNumber)?.doubleValue else { return nil }
            return Fact.Place(label: place["label"] as? String ?? "", onset: onset, end: end, noteIds: place["noteIds"] as? [String] ?? [])
        }
        func isMinor(_ key: Any?) -> Bool { (key as? [String: Any])?["mode"] as? String == "minor" }
        self.name = name
        certainty = circle["certainty"] as? String ?? "inferred"
        self.position = position
        minor = isMinor(circle["key"])
        runnerUpPosition = circle["runnerUpPosition"] as? Int
        runnerUpMinor = isMinor(circle["runnerUp"])
        runnerUpNote = circle["runnerUpNote"] as? String
        sectors = (circle["sectors"] as? [[String: Any]] ?? []).compactMap { sector in
            guard let position = sector["position"] as? Int else { return nil }
            return Sector(position: position, major: sector["major"] as? String ?? "", minor: sector["minor"] as? String ?? "", signature: sector["signature"] as? String ?? "")
        }
        neighbourPositions = (circle["neighbours"] as? [[String: Any]] ?? []).compactMap { $0["position"] as? Int }
        chords = (circle["chords"] as? [[String: Any]] ?? []).compactMap { chord in
            guard let number = chord["number"] as? Int, let position = chord["position"] as? Int, let place = place(chord["place"]) else { return nil }
            return Chord(number: number, symbol: chord["symbol"] as? String ?? "", degree: chord["degree"] as? String, position: position,
                         minor: chord["ring"] as? String == "minor", place: place,
                         function: chord["function"] as? String ?? "none", role: chord["role"] as? String ?? "")
        }
        outside = place(circle["outside"])
        scale = (circle["scaleNotes"] as? [[String: Any]] ?? []).compactMap { note in
            guard let pitch = note["pitch"] as? Int, let onset = (note["onset"] as? NSNumber)?.doubleValue,
                  let end = (note["end"] as? NSNumber)?.doubleValue else { return nil }
            return PlaybackNote(onset: onset, duration: end - onset, pitch: pitch, velocity: 80)
        }
        lines = circle["lines"] as? [String] ?? []
        zones = circle["zones"] as? [String] ?? []
    }

    /// Where the scale sounds, in ticks.
    var scaleRange: Range<Double>? {
        guard let first = scale.first, let last = scale.last else { return nil }
        return first.onset..<(last.onset + last.duration)
    }
}
