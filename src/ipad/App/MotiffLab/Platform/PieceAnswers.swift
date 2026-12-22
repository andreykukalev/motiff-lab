import Foundation

// The typed answers of music-core (step B5, blueprint 5.4, audit C3): each mirrors the JSON a facade writer writes
// (src/backend/MotiffLab.MusicCore/Facade/Answer*.cs), field for field with its name and type, for the fields the app reads.
// `FacadeAnswer.decode` reads an answer into one once; `PieceCore` makes the calls. A field that is not optional here is one
// music-core always writes: missing or of another type, the answer is not read and the broken contract is reported. An
// optional field is one music-core leaves out by design, or one the app read with a default before it was typed (step A7),
// kept so. tests/contracts/facade-answers holds the answers on the example piece; FacadeAnswerFixturesTests decodes them.

/// «Ноты крупнее» (`largerNotes`, `largerNotes.set`, contract 17; project file 19): the piece's step, 0 for the A4 layout,
/// the notes' size it gives in per cent and the largest step, music-core's rule (`Projects.LargerNotes`).
struct LargerNotesAnswer: Decodable, Equatable, Sendable {
    let step: Int
    let percent: Int
    let maxStep: Int
}

/// `select` (`Answer.Selection`): {"selection": {…}}.
struct SelectionAnswer: Decodable, Sendable {
    struct Selection: Decodable, Sendable {
        let onset: Double
        let end: Double
        let firstBar: Int
        let lastBar: Int
        let firstBeat: Int
        let lastBeat: Int
        let noteIds: [String]
        let filter: Filter
    }

    /// `Answer.Filter`: names a hand only when the selection is narrowed to one.
    struct Filter: Decodable, Sendable {
        let hand: String?
    }

    /// Always written, null with none.
    let selection: Selection?

    private enum CodingKeys: String, CodingKey { case selection }

    init(from decoder: Decoder) throws {
        selection = try decoder.container(keyedBy: CodingKeys.self).decodeNullable(Selection.self, forKey: .selection)
    }
}

/// The musician's own phrases (`Answer.Phrases`, contract 18, decision record 0043): `phrases` and `phrases.edit`. A piece
/// has none until the musician sets them: nothing finds any.
struct PhrasesAnswer: Decodable, Sendable {
    /// A phrase: its number from 1, the musician's name for it (null for none), where it lies (its ticks, its bars, the
    /// bar and beat it starts at, the span a tap selects), its parts, none while it is not divided, and the letters its
    /// parts would have with one more («Разделить здесь»: music-core's alphabet, never the app's).
    struct Phrase: Decodable, Sendable {
        let number: Int
        let name: String?
        let onset: Double
        let end: Double
        let firstBar: Int
        let lastBar: Int
        let bar: Int
        let beat: Int
        let selectable: SpanAnswer
        let parts: [Part]
        let splitLetters: [String]
    }

    /// A part of a divided phrase («3а», «3б»): its place in the phrase from 0, its letter in the player's language, its
    /// name (null for none) and where it lies.
    struct Part: Decodable, Sendable {
        let index: Int
        let letter: String
        let name: String?
        let onset: Double
        let end: Double
        let selectable: SpanAnswer
    }

    /// The phrase or part the musician stopped at («Продолжить с фразы N»): its span, its phrase's number and the part's
    /// place in it, null for a phrase whole.
    struct Remembered: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        let phrase: Int
        let part: Int?
    }

    /// A section of the form (`Answer.FormSection`, A, B, A′…): its letter, where it is, the sections it shares its music
    /// with, and the span a tap selects (at most 32 bars). The app's type is `FormSection`.
    struct Section: Decodable, Sendable {
        let id: String
        let label: String
        let passage: Passage
        let selectable: SpanAnswer?
        let sharesWith: [String]?
    }

    struct Passage: Decodable, Sendable {
        let onset: Double
        let end: Double
        let firstBar: Int
        let lastBar: Int
    }

    let phrases: [Phrase]
    let remembered: Remembered?
    /// The rest of the piece after the last boundary, which is no phrase (the whole piece with no phrases); null once
    /// a boundary at the piece's end closes the last phrase.
    let unmarked: Passage?
    /// What the project keeps of the phrases now, and (from `phrases.edit`) before the edit: one step of Undo.
    let state: PhraseState
    let previous: PhraseState?
    let sections: [Section]
}

/// What the project keeps of the musician's phrases, as music-core answers it ("state", "previous"): the ticks the phrases
/// end at, the ticks their parts are divided at, the names by the tick each phrase or part starts at, and the tick of the
/// place stopped at. Sent back as it is to undo or redo a step (`phrases.edit` "restore" and "expected").
struct PhraseState: Codable, Equatable, Sendable {
    struct Name: Codable, Equatable, Sendable {
        var at: Int
        var name: String
    }

    var ends: [Int]
    var cuts: [Int]
    var names: [Name]
    var partNames: [Name]
    var remembered: Int?

    /// The state as JSON, for a request.
    var json: String {
        (try? JSONEncoder().encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}

/// Where a shelf arrow goes (`phrases.neighbour`): the neighbouring phrase or part, null where there is none.
struct PhraseNeighbourAnswer: Decodable, Sendable {
    let place: SpanAnswer?
}

/// Two places bar by bar (`places.compare`): the bars paired in order, each pair with whether its notes are the same
/// (a bar with no partner has null on the other side and is not the same), and how many pairs are the same.
struct PlacesCompareAnswer: Decodable, Equatable, Sendable {
    struct Bar: Decodable, Equatable, Sendable {
        let first: Int?
        let second: Int?
        let same: Bool
    }

    let bars: [Bar]
    let same: Int
}

/// The playback score (`Answer.Playback`: `playback`, the reference's sounds): notes with
/// the pedal already in their lengths, tempos, the tempo shown, beats and bars; "hands" only `playback` writes.
struct PlaybackAnswer: Decodable, Sendable {
    struct Note: Decodable, Sendable {
        let onset: Double
        let duration: Double
        let pitch: Int
        let velocity: Int
        let track: Int
    }

    struct TempoChange: Decodable, Sendable {
        let at: Double
        let microsecondsPerQuarter: Double

        /// Quarter notes a minute, exact.
        var perMinute: Double { 60_000_000 / microsecondsPerQuarter }
    }

    /// A beat; "bar" and "beat" (within contract 12) were read with none when missing, so they stay optional.
    struct Beat: Decodable, Sendable {
        let at: Double
        let downbeat: Bool
        let bar: Int?
        let beat: Int?
    }

    struct Bar: Decodable, Sendable {
        let number: Int
        let onset: Double
        let beatTicks: Double
        let beatsPerBar: Double
    }

    /// "hands": each read as false when missing.
    struct Hands: Decodable, Sendable {
        let right: Bool?
        let left: Bool?
        let inferred: Bool?
    }

    /// "tempo" (`Answer.PlaybackTempoAnswer`, v0.5.4): read as no tempo when its source or the piece's is missing.
    struct StartTempo: Decodable, Sendable {
        let perMinute: Double?
        let source: String?
        let beat: String?
        let beatsPerMinute: Int?
        let piece: PieceTempo?
        let player: Int?
    }

    struct PieceTempo: Decodable, Sendable {
        let perMinute: Int?
        let source: String?
        let beatsPerMinute: Int?
    }

    let end: Double
    let notes: [Note]
    let tempos: [TempoChange]
    let tempo: StartTempo?
    let beats: [Beat]
    let bars: [Bar]
    let hands: Hands?
}

/// The piano roll's data (`RollAnswer.Write`, `PianoRollData`): `roll`, the notes and bars packed as `Scripts/roll/roll-model.ts`
/// reads them, and their names spelled for the keys. The app reads none of it: the roll page gets it whole
/// (`RollPage.load`), every field music-core writes.
struct RollAnswer: Decodable, Sendable {
    /// `RollNames`: one name per note, per key signature (from its tick) one per row, the same without the octave, each
    /// octave's name in words, and the voices music-core names for a player (`VoiceNames`: upper and lower where the file
    /// says which, v1.5 #330).
    struct Names: Decodable, Sendable {
        struct Voice: Decodable, Sendable {
            let track: Int
            let voice: Int
            let name: String
        }

        let notes: [String]
        let keyTicks: [Int]
        let rows: [[String]]
        let short: [String]
        let shortRows: [[String]]
        let octaves: [String]
        let voices: [Voice]
    }

    let ids: [String]
    /// Seven numbers a note: onset, duration, pitch, track, voice, hand and what is inferred.
    let notes: [Int]
    /// Four numbers a bar: onset, duration, beat length and number.
    let bars: [Int]
    let end: Int
    let names: Names
}

/// The piece's sources by the layers of decision record 0030 (`Answer.SourceLayers`): `sources.layers`, and the answer of
/// each of the Sources sheet's operations, which adds the "id" of what it made. music-core writes every field; the ones
/// with no value it writes null (`decodeNullable`).
struct SourceLayersAnswer: Decodable, Sendable {
    struct Original: Decodable, Sendable {
        let id: String
        let kind: String
        let shown: String
        let fileName: String
        let state: String
        /// ISO 8601, null unless the original was removed.
        let removedAt: String?
        let kept: String
        let pages: Int?
        let durationMs: Int?
        let hidden: Bool
        let notes: [String]
        let pageMarks: Int

        private enum CodingKeys: String, CodingKey {
            case id, kind, shown, fileName, state, removedAt, kept, pages, durationMs, hidden, notes, pageMarks
        }

        init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            id = try fields.decode(String.self, forKey: .id)
            kind = try fields.decode(String.self, forKey: .kind)
            shown = try fields.decode(String.self, forKey: .shown)
            fileName = try fields.decode(String.self, forKey: .fileName)
            state = try fields.decode(String.self, forKey: .state)
            removedAt = try fields.decodeNullable(String.self, forKey: .removedAt)
            kept = try fields.decode(String.self, forKey: .kept)
            pages = try fields.decodeNullable(Int.self, forKey: .pages)
            durationMs = try fields.decodeNullable(Int.self, forKey: .durationMs)
            hidden = try fields.decode(Bool.self, forKey: .hidden)
            notes = try fields.decode([String].self, forKey: .notes)
            pageMarks = try fields.decode(Int.self, forKey: .pageMarks)
        }
    }

    struct Notes: Decodable, Sendable {
        let id: String
        let role: String
        let name: String?
        let op: String
        let engine: String?
        /// ISO 8601, the provenance's time; null without one.
        let at: String?
        /// Null for Notes of no original (a version).
        let original: String?
        let state: String?
        let edits: Int
        let taken: Int
        let hidden: Bool

        private enum CodingKeys: String, CodingKey { case id, role, name, op, engine, at, original, state, edits, taken, hidden }

        init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            id = try fields.decode(String.self, forKey: .id)
            role = try fields.decode(String.self, forKey: .role)
            name = try fields.decodeNullable(String.self, forKey: .name)
            op = try fields.decode(String.self, forKey: .op)
            engine = try fields.decodeNullable(String.self, forKey: .engine)
            at = try fields.decodeNullable(String.self, forKey: .at)
            original = try fields.decodeNullable(String.self, forKey: .original)
            state = try fields.decodeNullable(String.self, forKey: .state)
            edits = try fields.decode(Int.self, forKey: .edits)
            taken = try fields.decode(Int.self, forKey: .taken)
            hidden = try fields.decode(Bool.self, forKey: .hidden)
        }
    }

    struct View: Decodable, Sendable {
        let id: String
        let kind: String
        /// Null for Notes of no original here.
        let group: String?
        let working: Bool
        let hidden: Bool
        let op: String

        private enum CodingKeys: String, CodingKey { case id, kind, group, working, hidden, op }

        init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            id = try fields.decode(String.self, forKey: .id)
            kind = try fields.decode(String.self, forKey: .kind)
            group = try fields.decodeNullable(String.self, forKey: .group)
            working = try fields.decode(Bool.self, forKey: .working)
            hidden = try fields.decode(Bool.self, forKey: .hidden)
            op = try fields.decode(String.self, forKey: .op)
        }
    }

    /// A draft of the piece, for the Sources group «Черновики» (v1.1, ADR 0034): its name, the caption music-core words,
    /// how many places it has, how many variants wait on its shelf, and how many of the приёмы of all its places are taken
    /// (step 6, c-4b).
    struct Draft: Decodable, Sendable {
        struct Techniques: Decodable, Sendable {
            let taken: Int
            let total: Int
        }

        let id: String
        let name: String
        let caption: String
        let createdAt: String
        let places: Int
        let shelf: Int
        let techniques: Techniques
        /// A guitar draft's version (v1.9); nil for any other draft.
        var guitar: GuitarDraftVersion? = nil
    }

    /// The working notes' id, null for a piece that is only its PDF.
    let working: String?
    let originals: [Original]
    let notes: [Notes]
    let views: [View]
    /// How many views are hidden from the switch.
    let hidden: Int
    /// The piece's drafts in the order they were made (since v1.1).
    let drafts: [Draft]

    private enum CodingKeys: String, CodingKey { case working, originals, notes, views, hidden, drafts }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        working = try fields.decodeNullable(String.self, forKey: .working)
        originals = try fields.decode([Original].self, forKey: .originals)
        notes = try fields.decode([Notes].self, forKey: .notes)
        views = try fields.decode([View].self, forKey: .views)
        hidden = try fields.decode(Int.self, forKey: .hidden)
        drafts = try fields.decode([Draft].self, forKey: .drafts)
    }
}

/// A bar's notes to correct (`CorrectionsAnswer` in OpenPiece.Corrections.cs), the answer of every corrections call: the
/// bar's notes as they sound, the imported notes taken out anywhere, the note editor's draft, and the count of corrections
/// with the layer's fields (`edits`, read from the same object). "added" only `corrections.add` writes.
struct CorrectionsAnswer: Decodable, Sendable {
    struct Note: Decodable, Sendable {
        let id: String
        let pitch: Int
        let name: String
        let atBar: Int
        let beat: Int
        /// The rest of the beat in words, null on the beat.
        let offset: String?
        let length: String
        let velocity: Int
        let edited: Bool
        let taken: Bool
        let canEarlier: Bool
        let canShorter: Bool

        private enum CodingKeys: String, CodingKey {
            case id, pitch, name, atBar, beat, offset, length, velocity, edited, taken, canEarlier, canShorter
        }

        init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            id = try fields.decode(String.self, forKey: .id)
            pitch = try fields.decode(Int.self, forKey: .pitch)
            name = try fields.decode(String.self, forKey: .name)
            atBar = try fields.decode(Int.self, forKey: .atBar)
            beat = try fields.decode(Int.self, forKey: .beat)
            offset = try fields.decodeNullable(String.self, forKey: .offset)
            length = try fields.decode(String.self, forKey: .length)
            velocity = try fields.decode(Int.self, forKey: .velocity)
            edited = try fields.decode(Bool.self, forKey: .edited)
            taken = try fields.decode(Bool.self, forKey: .taken)
            canEarlier = try fields.decode(Bool.self, forKey: .canEarlier)
            canShorter = try fields.decode(Bool.self, forKey: .canShorter)
        }
    }

    /// An imported note taken out; "offset" as a note's.
    struct Removed: Decodable, Sendable {
        let id: String
        let name: String
        let atBar: Int
        let beat: Int
        let offset: String?

        private enum CodingKeys: String, CodingKey { case id, name, atBar, beat, offset }

        init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            id = try fields.decode(String.self, forKey: .id)
            name = try fields.decode(String.self, forKey: .name)
            atBar = try fields.decode(Int.self, forKey: .atBar)
            beat = try fields.decode(Int.self, forKey: .beat)
            offset = try fields.decodeNullable(String.self, forKey: .offset)
        }
    }

    /// The id of the note `corrections.add` added; none in the other answers.
    let added: String?
    let bar: Int
    let notes: [Note]
    let removed: [Removed]
    let canUndo: Bool
    let changed: Bool
    let edits: EditsLayerAnswer

    private enum CodingKeys: String, CodingKey { case added, bar, notes, removed, canUndo, changed }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        added = try fields.decodeIfPresent(String.self, forKey: .added)
        bar = try fields.decode(Int.self, forKey: .bar)
        notes = try fields.decode([Note].self, forKey: .notes)
        removed = try fields.decode([Removed].self, forKey: .removed)
        canUndo = try fields.decode(Bool.self, forKey: .canUndo)
        changed = try fields.decode(Bool.self, forKey: .changed)
        edits = try EditsLayerAnswer(from: decoder)
    }
}

/// «Мои правки» as music-core answers it: "count", the corrections in the edit log, and with a layer (`CorrectionsSession`'s
/// `LaidCorrections`, written by `Answer.Layer` in Answer.Corrections.cs) "layer" ("on" or "off"), "moved" and "unfit"; a
/// piece opened strictly writes none of these three. In every corrections answer, and as the open answer's "edits"
/// (`OpenedEdits`).
struct EditsLayerAnswer: Decodable, Sendable {
    /// A correction laid on a near note of its pitch, not on the one it names.
    struct Moved: Decodable, Sendable {
        let noteId: String
        let to: String
        let bar: Int
    }

    /// A correction that no longer fits the notes, with music-core's reason and words.
    struct Unfit: Decodable, Sendable {
        let noteId: String
        let bar: Int
        let reason: String
        let text: String
    }

    let count: Int
    let layer: String?
    let moved: [Moved]?
    let unfit: [Unfit]?
}

/// The open answer's "edits" (`MusicCore.open`, OpenPiece.cs), written only for a piece opened with a layer.
struct OpenedEdits: Decodable, Sendable {
    let edits: EditsLayerAnswer?
}

/// A version compared with the piece bar by bar (`Answer.Performance`, decision record 0022): the answer of `performance`
/// and of the changes to a version. Read as before it was
/// typed: "performance" is needed, its fields each with the default it had, and a bar without its number left out.
struct PerformanceAnswer: Decodable, Sendable {
    struct Performance: Decodable, Sendable {
        let head: VersionHead
        let matched: Int?
        let printed: Int?
        let bars: [Bar]?

        private enum CodingKeys: String, CodingKey { case matched, printed, bars }

        init(from decoder: Decoder) throws {
            head = try VersionHead(from: decoder)
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            matched = try fields.decodeIfPresent(Int.self, forKey: .matched)
            printed = try fields.decodeIfPresent(Int.self, forKey: .printed)
            bars = try fields.decodeIfPresent([Bar].self, forKey: .bars)
        }
    }

    struct Bar: Decodable, Sendable {
        let bar: Int?
        let span: SpanAnswer?
        let aligned: Bool?
        let kind: String?
        let marker: String?
        let dismissed: Bool?
        let taken: Bool?
        let notHeard: [String]?
        /// Only how many there are is read.
        let played: [Counted]?
        let artefacts: [Counted]?
    }

    let performance: Performance
}

/// The versions of the piece (`Answer.Performances`): `performances`. A missing list is none.
struct PerformancesAnswer: Decodable, Sendable {
    let performances: [VersionHead]?
}

/// A version as `PerformanceHead` writes it, in `performances` and at the head of `performance`; read with the defaults it
/// had, and left out without its id.
struct VersionHead: Decodable, Sendable {
    let id: String?
    let name: String?
}

/// A span in ticks (`Answer.Span`), each end read as none when missing.
struct SpanAnswer: Decodable, Equatable, Sendable {
    let onset: Double?
    let end: Double?
}

/// An entry of a list the app only counts: any JSON value, read as nothing.
struct Counted: Decodable, Sendable {
    init(from decoder: Decoder) throws {}
}

extension KeyedDecodingContainer {
    /// A field music-core always writes, null when it has no value: nil for null; a missing key throws, as for any field
    /// it always writes.
    func decodeNullable<T: Decodable>(_ type: T.Type, forKey key: Key) throws -> T? {
        guard contains(key) else {
            throw DecodingError.keyNotFound(key, .init(codingPath: codingPath, debugDescription: "music-core always writes \"\(key.stringValue)\""))
        }
        return try decodeNil(forKey: key) ? nil : decode(type, forKey: key)
    }
}

/// `metronome.clicks` (piece 0): a bar of the metronome's click pattern for the metronome clicking on its own: the
/// places to a beat, each place's level in order (0 silent, 1 a part of a beat, 2 a beat, 3 the bar's first beat) and
/// which bars click in turn.
struct ClickBarAnswer: Decodable, Sendable, Equatable {
    let parts: Int
    let levels: [Int]
    let cycle: [Bool]
}

/// `playback.clicks`: the pattern over the bars the piece plays, for the engine clicking with the notes: each place's
/// tick, its level and whether a full bar starts there, one for one in time order, and which bars click in turn.
struct ClicksAnswer: Decodable, Sendable, Equatable {
    let at: [Double]
    let levels: [Int]
    let starts: [Bool]
    let cycle: [Bool]
}
