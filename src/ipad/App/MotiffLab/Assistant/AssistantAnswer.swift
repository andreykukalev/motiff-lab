import Foundation

/// A checked answer of the assistant as the app draws it (docs/assistant-answer.md; ADR 0045, section 6): the point, its
/// parts with their sources, tables, links and actions. Read from the reply and kept with the conversation in the same
/// shape; a block, an action or a source this iPad does not know is left out, the rest of the answer stays.
struct AssistantAnswer: Codable, Equatable, Sendable {
    /// What a part rests on: «Из нот», «Прочтение», «Общие знания».
    enum Source: String, Codable, Equatable, Sendable {
        case notes, reading, knowledge
    }

    /// The app's own sentence said instead of an answer.
    enum Said: String, Codable, Equatable, Sendable {
        /// «Я здесь только для музыки и этой пьесы.»
        case offSubject
        /// What was asked is done, in the app's own line (`AssistantExchange.done`), or stands on a card for the musician.
        case done
    }

    /// What the piece lacks for the answer, said on a line of its own with its action.
    enum Missing: String, Codable, Equatable, Sendable {
        /// «Композитор не указан», «Указать композитора».
        case composer
    }

    /// Bars as numbered in the notes, a pickup as 0, with the beats the answer names and the signs of their parts.
    struct Place: Codable, Equatable, Sendable {
        struct Beats: Codable, Equatable, Sendable {
            var from: Int?
            var fromPart: String?
            var to: Int?
            var toPart: String?
        }

        var from: Int
        var to: Int
        var beats: Beats?

        /// Its address, as music-core reads the same numbers (`AnswerBars.Numerals`): in one bar a beat alone is that beat; the
        /// beat of a pickup is where the pickup starts. nil for bars that are none (a reply no version of music-core writes).
        var address: BarSpan? {
            guard from <= to else { return nil }
            var first = beats?.from.map { BarBeat(bar: from, beat: $0, part: BeatPart(sign: beats?.fromPart)) }
            var last = beats?.to.map { BarBeat(bar: to, beat: $0, part: BeatPart(sign: beats?.toPart)) }
            if from == to, first != nil || last != nil {
                first = first ?? BarBeat(bar: from, beat: 1)
                last = last ?? BarBeat(bar: to, beat: first?.beat ?? 1)
            }
            return from == 0 && to > 0 ? BarSpan(bars: from...to, to: last, pickup: first) : BarSpan(bars: from...to, from: first, to: last)
        }
    }

    /// Words of the answer, with at most one link.
    struct Inline: Codable, Equatable, Sendable {
        var text: String
        /// An app's fact, by its id in `facts`.
        var fact: String?
        /// A glossary term, by its id in `terms`.
        var term: String?
        /// A place in the notes; VoiceOver says it from these numbers, not from `text`.
        var bars: Place?
    }

    struct Table: Codable, Equatable, Sendable {
        /// The head; its first is empty when the first column names the rows.
        var columns: [String]
        /// Each row as long as `columns`.
        var rows: [[[Inline]]]
    }

    /// A line of a list in the app's own answer: where, and what is there («2–4», «Am → E → Am»).
    struct Row: Codable, Equatable, Sendable {
        var bars: Place
        var text: String
    }

    enum Block: Codable, Equatable, Sendable {
        case text([Inline])
        case table(Table)
        /// `chords`: the texts are chords in a row.
        case rows([Row], chords: Bool)
        case places([Place])
    }

    enum Action: Codable, Equatable, Sendable {
        /// Plays the bars from the notes.
        case play(label: String, bars: Place)
        /// Plays the bars as written, then as the draft has them; that draft is not offered for acceptance.
        case compare(label: String, bars: Place, draft: Draft)
        /// Plays the places one after another.
        case playAll(label: String, places: [Place])
        /// Asks another of the app's own questions, by its id (`AssistantReadyQuestion`).
        case ask(label: String, question: String)
    }

    /// The entry `index` of "drafts" in the result of the tool call `call`, among the calls of the question.
    struct Draft: Codable, Equatable, Sendable {
        var call: String
        var index: Int
    }

    struct Part: Codable, Equatable, Sendable {
        var heading: String
        var source: Source
        /// What the part states and the app did not determine ("chord"): the line «Приложение этого не определило».
        var undetermined: String?
        var blocks: [Block]
        var actions: [Action]
    }

    var said: Said?
    var lead: [Inline]
    var more: [Block]
    var sources: [Source]
    var missing: [Missing]
    var parts: [Part]
    /// What the whole answer offers under it; nil for an answer of the model, whose actions are its parts'.
    var actions: [Action]?
    /// The context's facts the answer links, as music-core wrote them.
    var facts: [JSONValue]
    /// The glossary terms it links.
    var terms: [JSONValue]

    /// An answer that only says that the app did what was asked, as the conversation's history keeps it.
    static let doneText = "[[done]]"

    /// Nothing in it to draw: the app's line of what it did says everything.
    var isEmpty: Bool {
        said != .offSubject && lead.isEmpty && more.isEmpty && missing.isEmpty && parts.isEmpty
    }

    /// What a tap on the words opens: the fact's chord, key or place, or the term's line; nil for plain words, a place
    /// (its bars are in the words) and a fact with nothing to open.
    func link(of inline: Inline) -> AnswerLink? {
        if let id = inline.fact { return facts.first { $0["id"]?.string == id }.flatMap { AnswerLink($0) } }
        if let id = inline.term { return terms.first { $0["id"]?.string == id }.flatMap { AnswerLink(term: $0, said: inline.text) } }
        return nil
    }

    /// The drafts the answer compares with the notes, which are heard and not accepted.
    var compared: [Draft] {
        parts.flatMap(\.actions).compactMap { if case let .compare(_, _, draft) = $0 { draft } else { nil } }
    }

    /// The places it lists, which are ringed in the notes together.
    var listed: [BarSpan] {
        (more + parts.flatMap(\.blocks)).flatMap { block -> [BarSpan] in
            guard case let .places(places) = block else { return [] }
            return places.compactMap(\.address)
        }
    }
}

// Reading: a list's element of a kind this iPad does not know is left out, so a later music-core may add one.
extension AssistantAnswer {
    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        said = try? fields.decodeIfPresent(Said.self, forKey: .said)
        lead = try fields.decode([Inline].self, forKey: .lead)
        more = try fields.decode(KnownOnly<Block>.self, forKey: .more).elements
        sources = try fields.decode(KnownOnly<Source>.self, forKey: .sources).elements
        missing = try fields.decode(KnownOnly<Missing>.self, forKey: .missing).elements
        parts = try fields.decode([Part].self, forKey: .parts)
        actions = try fields.decodeIfPresent(KnownOnly<Action>.self, forKey: .actions)?.elements
        facts = try fields.decode([JSONValue].self, forKey: .facts)
        terms = try fields.decode([JSONValue].self, forKey: .terms)
    }
}

extension AssistantAnswer.Part {
    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        heading = try fields.decode(String.self, forKey: .heading)
        // A source this iPad does not know promises nothing: the weakest claim about the notes is the assistant's reading.
        source = (try? fields.decode(AssistantAnswer.Source.self, forKey: .source)) ?? .reading
        undetermined = try fields.decodeIfPresent(String.self, forKey: .undetermined)
        blocks = try fields.decode(KnownOnly<AssistantAnswer.Block>.self, forKey: .blocks).elements
        actions = try fields.decode(KnownOnly<AssistantAnswer.Action>.self, forKey: .actions).elements
    }
}

extension AssistantAnswer.Block {
    private enum CodingKeys: String, CodingKey { case kind, inlines, rows, chords, places }
    private enum Kind: String, Codable { case text, table, rows, places }
    /// A place of a list, in an object of its own.
    private struct Listed: Codable {
        var bars: AssistantAnswer.Place
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .text: self = .text(try fields.decode([AssistantAnswer.Inline].self, forKey: .inlines))
        case .table: self = .table(try AssistantAnswer.Table(from: decoder))
        case .rows: self = .rows(try fields.decode([AssistantAnswer.Row].self, forKey: .rows), chords: try fields.decode(Bool.self, forKey: .chords))
        case .places: self = .places(try fields.decode([Listed].self, forKey: .places).map(\.bars))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .text(inlines):
            try fields.encode(Kind.text, forKey: .kind)
            try fields.encode(inlines, forKey: .inlines)
        case let .table(table):
            try fields.encode(Kind.table, forKey: .kind)
            try table.encode(to: encoder)
        case let .rows(rows, chords):
            try fields.encode(Kind.rows, forKey: .kind)
            try fields.encode(chords, forKey: .chords)
            try fields.encode(rows, forKey: .rows)
        case let .places(places):
            try fields.encode(Kind.places, forKey: .kind)
            try fields.encode(places.map(Listed.init), forKey: .places)
        }
    }
}

extension AssistantAnswer.Action {
    private enum CodingKeys: String, CodingKey { case kind, label, bars, draft, places, question }
    private enum Kind: String, Codable { case play, compare, playAll, ask }
    /// A place of `playAll`, in an object of its own.
    private struct Listed: Codable {
        var bars: AssistantAnswer.Place
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let label = try fields.decode(String.self, forKey: .label)
        func bars() throws -> AssistantAnswer.Place { try fields.decode(AssistantAnswer.Place.self, forKey: .bars) }
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .play: self = .play(label: label, bars: try bars())
        case .compare: self = .compare(label: label, bars: try bars(), draft: try fields.decode(AssistantAnswer.Draft.self, forKey: .draft))
        case .playAll: self = .playAll(label: label, places: try fields.decode([Listed].self, forKey: .places).map(\.bars))
        case .ask: self = .ask(label: label, question: try fields.decode(String.self, forKey: .question))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .play(label, bars):
            try fields.encode(Kind.play, forKey: .kind)
            try fields.encode(label, forKey: .label)
            try fields.encode(bars, forKey: .bars)
        case let .compare(label, bars, draft):
            try fields.encode(Kind.compare, forKey: .kind)
            try fields.encode(label, forKey: .label)
            try fields.encode(bars, forKey: .bars)
            try fields.encode(draft, forKey: .draft)
        case let .playAll(label, places):
            try fields.encode(Kind.playAll, forKey: .kind)
            try fields.encode(label, forKey: .label)
            try fields.encode(places.map(Listed.init), forKey: .places)
        case let .ask(label, question):
            try fields.encode(Kind.ask, forKey: .kind)
            try fields.encode(label, forKey: .label)
            try fields.encode(question, forKey: .question)
        }
    }
}

/// A list read without the elements this iPad cannot read.
private struct KnownOnly<Element: Decodable>: Decodable {
    private struct Entry: Decodable {
        let element: Element?

        init(from decoder: Decoder) throws { element = try? Element(from: decoder) }
    }

    let elements: [Element]

    init(from decoder: Decoder) throws {
        elements = try [Entry](from: decoder).compactMap(\.element)
    }
}
