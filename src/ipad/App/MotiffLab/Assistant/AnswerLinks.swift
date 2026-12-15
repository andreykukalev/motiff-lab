import Foundation

/// What a word of an answer opens (the Assistant links, option А, Andrei 2026-12-09): a chord's card, a key on the circle of
/// fifths, a term's line, or a place in the notes. Only what the app knows is a link: a fact music-core gave for the
/// question (its "shows", "chord", "key", "bars") or a term of the list the context sent (music-core's AnswerTerms), never
/// a word of the model's own. A link is drawn in the accent and underlined; a citation with nothing to open is not.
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
    /// The words the answer shows: the fact's "shows" (else its line), or the model's words for a term.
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

    /// The link of a fact the answer cites, from its digest item; nil when it opens nothing: no chord, key, words to show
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

    /// Whether a marker of the answer is a term's, [[term.id|words]], rather than a citation.
    static func isTerm(_ marker: String) -> Bool {
        marker.split(separator: ".", maxSplits: 1).first == "term" && marker.contains(".")
    }

    /// A [[term.id|words]] of the answer: its words, linked to the term the context's "terms" lists; plain words when it
    /// lists none (music-core already took out a term the context did not offer).
    static func term(_ marker: String, in context: JSONValue) -> AnswerPiece {
        let body = marker.drop { $0 != "." }.dropFirst()
        let id = String(body.prefix { $0 != "|" })
        let term = context["terms"]?.items.first { $0["id"]?.string == id }
        let words = body.contains("|") ? String(body.drop { $0 != "|" }.dropFirst()) : term?["name"]?.string ?? ""
        guard let term, let name = term["name"]?.string else { return AnswerPiece(text: words) }
        return AnswerPiece(text: words, link: AnswerLink(
            kind: .term, title: words, heading: name, line: term["line"]?.string, opens: term["opens"]?.string, target: term["target"]?.string
        ))
    }

    /// The words before a citation without the name it shows, when they end with it as a word of their own ("аккорд Am "
    /// before Am: "аккорд "); nil when they do not.
    static func saying(_ title: String, before words: String) -> String? {
        let trimmed = words.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression)
        guard !title.isEmpty, trimmed.lowercased().hasSuffix(title.lowercased()) else { return nil }
        let start = trimmed.index(trimmed.endIndex, offsetBy: -title.count)
        if start > trimmed.startIndex, trimmed[trimmed.index(before: start)].isLetter || trimmed[trimmed.index(before: start)].isNumber { return nil }
        return String(trimmed[..<start])
    }
}

/// What an answer brings beside its words (the reply's "asks" and "actions", the Assistant links): the questions to ask
/// next and the engine's actions under it. An older API sends neither.
struct AnswerExtras: Equatable, Sendable {
    var asks: [String] = []
    var actions: [AnswerActionOffer] = []

    init() {}

    init(_ reply: JSONValue) {
        asks = reply["asks"]?.items.compactMap(\.string) ?? []
        actions = reply["actions"]?.items.compactMap(AnswerActionOffer.init) ?? []
    }
}

/// An action under an answer, as music-core's AnswerActions wrote it: listen to bars, a key on the circle of fifths, the
/// piece map; with its button's words in the engine's language.
struct AnswerActionOffer: Codable, Equatable, Sendable {
    var kind: String
    var label: String
    var bars: ClosedRange<Int>?
    var key: AnswerLink.Key?

    init?(_ json: JSONValue) {
        guard let kind = json["kind"]?.string, let label = json["label"]?.string else { return nil }
        self.kind = kind
        self.label = label
        bars = json["bars"]?.bars
        key = AnswerLink.Key(json["key"])
        guard action != nil else { return nil }
    }

    /// What a tap does; nil for a kind this iPad does not know.
    var action: AnswerAction? {
        switch kind {
        case "listen": bars.map { .listen($0) }
        case "circle": key.map { .reference(.key(fifths: $0.fifths, minor: $0.minor)) }
        case "map": .map
        default: nil
        }
    }
}

/// What a tap in an answer asks of the screen behind the conversation: the score, the transport, the Reference, the map,
/// or the conversation itself (a question to ask next). `ScoreScreenContent.answerAction` routes them all.
enum AnswerAction: Equatable, Sendable {
    /// The assistant's practice action (`practice.suggest`).
    case practise(AssistantPracticeOffer)
    /// The bars selected and played once.
    case listen(ClosedRange<Int>)
    /// The bars selected.
    case select(ClosedRange<Int>)
    /// The bars ringed and brought into view, the selection left as it is (Andrei's answer 3); nil when the card that rang
    /// them closes: the ring is put away and the fact chosen in Insights, the rings' owner, ringed again.
    case highlight(ClosedRange<Int>?)
    case reference(ReferenceStart)
    case map
    /// A question to ask next, asked in the same conversation.
    case ask(String)
}

/// The answer's words with its links: which card a tap opens and the ring it changes, and the address a link's words carry
/// (`scheme`, drawn in AnswerLinkViews.swift).
enum AnswerText {
    static let scheme = "motiff-answer"

    /// A link tapped (`tapped`) or its card closed (nil): the card open next, and the ring it changes in the notes. A place's
    /// or a chord's bars are ringed while its card is open; a key (most of the piece) and a term ring none; a ring is put
    /// away when its card closes or another opens without one, so no answer leaves a ring behind (E-links-3).
    static func turn(_ pieces: [AnswerPiece], opened: Int?, tapped: Int?) -> (opened: Int?, ring: AnswerAction?) {
        let next = tapped == opened ? nil : tapped
        if let next, let bars = rings(pieces, next) { return (next, .highlight(bars)) }
        return (next, opened.flatMap { rings(pieces, $0) } == nil ? nil : .highlight(nil))
    }

    private static func rings(_ pieces: [AnswerPiece], _ index: Int) -> ClosedRange<Int>? {
        guard pieces.indices.contains(index), let kind = pieces[index].link?.kind, kind != .key, kind != .term else { return nil }
        return pieces[index].bars
    }

    /// The piece a link's address names.
    static func index(of url: URL) -> Int? {
        guard url.scheme == scheme else { return nil }
        return Int(url.absoluteString.dropFirst(scheme.count + 1))
    }
}
