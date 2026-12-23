import Foundation

/// What a word of an answer opens (the Assistant links, option А, Andrei 2026-12-09): a chord's card, a key on the circle of
/// fifths, a term's line, or a place in the notes. Only what the app knows is a link: a fact or a term the answer carries
/// as music-core wrote it (`AssistantAnswer.link`), never a word of the model's own.
struct AnswerLink: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable {
        case chord, key, term, place
    }

    /// A chord as the Reference's chord card takes it, with its step and role in the key when the engine named them.
    struct Chord: Codable, Equatable, Sendable {
        var step: Int
        var alter: Int
        var type: String
        var numeral: String?
        var functionName: String?
        var key: Key?

        /// "i · тоника", as the key's card names its chords; nil without a step.
        var role: String? {
            guard let numeral else { return nil }
            return [numeral, functionName].compactMap { $0 }.joined(separator: " · ")
        }
    }

    struct Key: Codable, Equatable, Sendable {
        var fifths: Int
        var minor: Bool

        init(fifths: Int, minor: Bool) {
            self.fifths = fifths
            self.minor = minor
        }

        /// {"fifths", "mode"}; nil when it is not one.
        init?(_ json: JSONValue?) {
            guard let fifths = json?["fifths"]?.int, (-7...7).contains(fifths) else { return nil }
            self.init(fifths: fifths, minor: json?["mode"]?.string == "minor")
        }
    }

    var kind: Kind
    /// The card's title: the fact's "shows" (else its line), or the model's words for a term.
    var title: String
    /// The card's title where it differs from the words: a term's own name.
    var heading: String?
    /// The engine's line for the fact, or the term's line.
    var line: String?
    var doubt: String?
    var chord: Chord?
    var key: Key?
    /// A term's way on ("keys", "chord", "scale", "explorer", "map", "none") and what it opens there.
    var opens: String?
    var target: String?

    /// The link of a fact the answer names, from its item; nil when it opens nothing: no chord, key, words to show
    /// or bars.
    init?(_ item: JSONValue) {
        let line = item["text"]?.string
        let title = item["shows"]?.string ?? line ?? ""
        if let chord = item["chord"], let step = chord["step"]?.int, let alter = chord["alter"]?.int, let type = chord["type"]?.string {
            self.init(kind: .chord, title: title, line: line, chord: Chord(
                step: step, alter: alter, type: type, numeral: chord["numeral"]?.string, functionName: chord["functionName"]?.string, key: Key(chord["key"])
            ))
        } else if let key = Key(item["key"]) {
            self.init(kind: .key, title: title, line: line, key: key)
        } else if item["shows"]?.string != nil || item["bars"]?.bars != nil {
            self.init(kind: .place, title: title, line: line)
        } else {
            return nil
        }
        doubt = item["doubt"]?.string
    }

    init(kind: Kind, title: String, heading: String? = nil, line: String? = nil, chord: Chord? = nil, key: Key? = nil, opens: String? = nil, target: String? = nil) {
        self.kind = kind
        self.title = title
        self.heading = heading
        self.line = line
        self.chord = chord
        self.key = key
        self.opens = opens
        self.target = target
    }

    /// The link of a glossary term an answer names in the words `said`, from its item in the answer's "terms".
    init(term: JSONValue, said: String) {
        self.init(
            kind: .term, title: said, heading: term["name"]?.string, line: term["line"]?.string,
            opens: term["opens"]?.string, target: term["target"]?.string
        )
    }
}
