import Foundation

// The Insights stream's facts as music-core states them (facade `understand`) and the ideas kept (`ideas`), decoded once:
// values only, no state and no view (the stream's state is InsightsController's).

/// A fact about the selection, as music-core states it (facade `understand`): a short claim in the piece's language, its
/// lens and how certain it is, the evidence it rests on, the places in the score it names, and the Try chips music-core
/// offers for it. The app never words or works out a fact itself (0013).
struct Fact: Identifiable, Equatable, Sendable {
    struct Place: Equatable, Sendable {
        var label: String
        var onset: Double
        var end: Double
        var noteIds: [String]
        /// «такты 2–4», «такты 32–33, 35–36»: the bars, said small after the label (v1.16 «Как сыграть»); nil where the
        /// label says them.
        var bars: String?
    }

    /// A way to try something with the fact (0018 section 6): music-core's chip id and its label.
    struct Try: Equatable, Sendable {
        var id: String
        var label: String
    }

    var id: String
    /// "rhythm", "melody", "key", "structure", "character" or "harmony".
    var lens: String
    /// "detected", "inferred", "uncertain" or "interpretation".
    var certainty: String
    var text: String
    /// The fact in one short line for the stream when the text lists what it counts; nil when the text is already one line.
    var brief: String?
    var basis: String
    /// "Rests on recognised notes still to check in bar 5." when the fact does (#352); nil otherwise.
    var doubt: String?
    /// The doubt for VoiceOver where `doubt` writes its bars in numerals (the hints of "tryFirst"); nil otherwise.
    var doubtSpoken: String?
    var places: [Place]
    var tries: [Try]

    init?(answer: [String: Any]) {
        guard let id = answer["id"] as? String, let text = answer["text"] as? String else { return nil }
        self.id = id
        lens = answer["lens"] as? String ?? "structure"
        certainty = answer["certainty"] as? String ?? "inferred"
        self.text = text
        brief = answer["brief"] as? String
        basis = answer["basis"] as? String ?? ""
        doubt = answer["doubt"] as? String
        doubtSpoken = answer["doubtSpoken"] as? String
        places = (answer["places"] as? [[String: Any]] ?? []).compactMap { place in
            guard let onset = (place["onset"] as? NSNumber)?.doubleValue, let end = (place["end"] as? NSNumber)?.doubleValue else { return nil }
            return Place(label: place["label"] as? String ?? "", onset: onset, end: end, noteIds: place["noteIds"] as? [String] ?? [],
                         bars: place["bars"] as? String)
        }
        tries = (answer["tryChips"] as? [[String: Any]] ?? []).compactMap { chip in
            guard let id = chip["id"] as? String, let label = chip["label"] as? String else { return nil }
            return Try(id: id, label: label)
        }
    }

    /// A fact about what an engine worked out for the page, in its `lens`: how the guitar version was made (`guitar.view`,
    /// v1.9 и-3, «Гитара») or how the fingering shown was chosen (`fingering.suggest`, v1.10, «Аппликатура»); inferred (the
    /// engine's choice, never the notes'), with its places; music-core states no evidence or Try for it.
    init(placed fact: PlacedFact, lens: String) {
        id = fact.id
        self.lens = lens
        certainty = "inferred"
        text = fact.text
        brief = nil
        basis = ""
        doubt = nil
        places = fact.places.map { Place(label: $0.label, onset: $0.onset, end: $0.end, noteIds: $0.noteIds) }
        tries = []
    }

    /// The lens of the guitar version's facts: shown while a guitar version is on the page, after the selection's.
    static let guitarLens = "guitar"
    /// The lens of a fingering suggestion's facts: shown while the suggestion is on the page (v1.10).
    static let fingeringLens = "fingering"

    /// What the stream shows (music-core's `MotifFact.Claim`): the brief, else the text.
    var claim: String { brief ?? text }

    /// Whether Evidence has more to open than the claim says: the evidence, or the text the brief stands for.
    var hasEvidence: Bool { !basis.isEmpty || brief != nil }
}

/// What music-core understood about the selection (facade `understand`): every fact (the motif's, the structure's, the
/// phrase's close, the character's, the harmony's), those the stream leads with under Main, and the three strongest.
struct Understanding: Equatable, Sendable {
    /// A sign the score draws in the selected bars (facade `understand` "signs", v1.16 «Как читать эти знаки»): its kind,
    /// music-core's one line and where it is first drawn: in words, and the tick its bar starts at, for the page to
    /// frame it there (2.0 stage 3); no tick for a sign every line starts with.
    struct Sign: Equatable, Sendable {
        var kind: String
        /// What it is called here, and what it means in a sentence or two.
        var name: String
        var detail: String
        var place: String
        var tick: Double?
    }

    /// The lenses in the order the stream lists them (testing item 14): the harmony and the character, which holds the
    /// texture, first, as Main leads with them; then the structure, the line, the rhythm, the key.
    static let lenses = ["harmony", "character", "structure", "melody", "rhythm", "key"]

    var facts: [Fact]
    /// The fact ids under Main (`FactRanking.Main`): the harmonic motion, the texture, the strongest of the rest.
    var main: [String]
    var strongest: [String]
    /// Every fact id in the order the stream lists a lens (`FactRanking.InStream`): those naming places first,
    /// interpretations last.
    var inStream: [String]
    /// The signs drawn in the selected bars, in the key shown when it was read, in the order first drawn.
    var signs: [Sign]
    /// Where else the selection's harmony is heard (facade `understand` "returns", v1.17, music-core's `HarmonyReturns`): its
    /// move and the places, or the line that it is heard nowhere else, in the key shown when it was read; nil where the
    /// selection holds fewer than two clear chords in a row. Not one of `facts`: the stream shows it in its own row.
    var returns: Fact?
    /// The hints of the lens «Сам» music-core can answer (facade `understand` "tryFirst", v1.18, `TryFirstHints`): where the
    /// line goes, the first note of each hand, the key and its home, the chords, in the key shown when it was read. Not
    /// one of `facts`: only the lens shows them, each behind its closed row (`TryFirstRows`).
    var tryFirst: [Fact]

    init?(answer: String) {
        guard let object = facadeObject(answer), object["error"] == nil else { return nil }
        func read(_ value: Any?) -> [Fact] { (value as? [[String: Any]] ?? []).compactMap(Fact.init(answer:)) }
        let motif = object["motif"] as? [String: Any]
        let structure = object["structure"] as? [String: Any]
        let harmony = object["harmony"] as? [String: Any]
        facts = read(motif?["facts"]) + read(structure?["facts"]) + read(object["phrase"]) + read(object["character"]) + read(harmony?["facts"])
        main = object["main"] as? [String] ?? []
        strongest = object["strongest"] as? [String] ?? []
        inStream = object["inStream"] as? [String] ?? []
        signs = (object["signs"] as? [[String: Any]] ?? []).compactMap { sign in
            guard let kind = sign["kind"] as? String, let name = sign["name"] as? String else { return nil }
            return Sign(kind: kind, name: name, detail: sign["detail"] as? String ?? "", place: sign["where"] as? String ?? "", tick: (sign["tick"] as? NSNumber)?.doubleValue)
        }
        returns = (object["returns"] as? [String: Any]).flatMap(Fact.init(answer:))
        tryFirst = read(object["tryFirst"])
    }

    /// The lenses that have facts, in the stream's order.
    var lensesShown: [String] {
        Self.lenses.filter { lens in facts.contains { $0.lens == lens } }
    }

    /// The facts under Main, in music-core's order.
    var mainFacts: [Fact] {
        main.compactMap { id in facts.first { $0.id == id } }
    }

    /// A lens's facts under Details, those under Main left out, in music-core's stream order.
    func facts(of lens: String) -> [Fact] {
        let order = Dictionary(inStream.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return facts.enumerated()
            .filter { $0.element.lens == lens && !main.contains($0.element.id) }
            .sorted { (order[$0.element.id] ?? Int.max, $0.offset) < (order[$1.element.id] ?? Int.max, $1.offset) }
            .map(\.element)
    }
}

/// An idea kept with the project (facade `ideas`, `idea.keep`): its name, the passage it was kept on, and the phrase anchor
/// it is attached to (#318), which says on which phrase the stream shows it.
struct KeptIdea: Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var onset: Double
    var end: Double
    var firstBar: Int
    var lastBar: Int

    init(_ idea: IdeasAnswer.Idea) {
        id = idea.id
        name = idea.name
        onset = idea.phrase.span.onset
        end = idea.phrase.span.end
        firstBar = idea.phrase.bars.first
        lastBar = idea.phrase.bars.last
    }
}
