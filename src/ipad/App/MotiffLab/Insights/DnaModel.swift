import Foundation

/// The map of the whole piece as music-core answers `dna` (0018 section 11; testing item 22): the form's sections lettered
/// by what they share, the key lane, a chord per bar with the closes, the density, new material, register and dynamics,
/// and the ideas with every place each is heard. Every lane says how far it is filled.
struct DnaMap: Sendable {
    struct Mark: Sendable, Equatable {
        /// "original", "exact", "transposed", "varied" or "inverted".
        var kind: String
        var onset: Double
        var end: Double
        var firstBar: Int
        var lastBar: Int
    }

    struct Idea: Sendable, Identifiable {
        var id: String
        var title: String
        var summary: String
        var fromSelection: Bool
        var onset: Double
        var end: Double
        var marks: [Mark]
        /// What it is without its bars, «Тема», «Контраст · B» (v1.15: the place first, the bars after); empty where the title
        /// gives only its number.
        var name = ""
    }

    struct Key: Sendable {
        var label: String
        var minor: Bool
        var inferred: Bool
        var onset: Double
        var end: Double
        /// Where the recognised notes still to check are when the key is read from them (#352); nil otherwise.
        var doubt: String? = nil
        /// The bar it starts in (v1.19: «Другие ряды» names where the key changes).
        var firstBar = 0

        /// «ля минор», or «ля минор, предположительно» when the app chose it.
        func name(_ text: UIText) -> String {
            inferred ? text.format("dna.keyAssumed", label) : label
        }
    }

    struct Chord: Sendable {
        var bar: Int
        var symbol: String
        var clear: Bool
        /// Its step of the bar's key as a Roman numeral: "i", "V7" (testing item 30).
        var degree = ""
        /// "tonic", "subdominant", "dominant" or "none".
        var function = "none"
        /// Why it is uncertain when it rests on recognised notes still to check (#352); nil otherwise.
        var doubt: String?
    }

    /// A chord the piece or a section is built on (music-core's `MainChords`: clear chords by bars held, at most six).
    struct MainChord: Sendable, Equatable {
        var symbol: String
        var degree: String
        /// "tonic", "subdominant", "dominant" or "none".
        var function: String
        /// The bars that hold it, in order.
        var bars: [Int]
    }

    /// A section's chords: the ones it is built on, whether they are read surely enough to play over, and the progression it
    /// stands on.
    struct SectionHarmony: Sendable, Equatable {
        var id: String
        var clear: Bool
        var main: [MainChord]
        var stands: Progression?
    }

    /// From the start of a bar to the end of another, in ticks and bars.
    struct Passage: Sendable, Equatable, Decodable {
        var onset: Double
        var end: Double
        var firstBar: Int
        var lastBar: Int
    }

    /// A succession of chords heard again (music-core's `ChordProgressions`, v1.15 «Ходы гармонии»; Andrei 2026-12-07 20:54Z:
    /// a chord is heard after the one before it): every word is music-core's.
    struct Progression: Sendable, Equatable {
        /// «Am → E → Am».
        var symbols: String
        /// «T → D → T», or the steps where a chord has no function.
        var steps: String
        /// «Раздел A стоит на Am → E → Am · T → D → T · 7 раз».
        var line: String
        /// The form's sections it is heard in, by id.
        var sections: [String]
        /// Every place it is heard, in time order.
        var passages: [Passage]
    }

    /// The time signature of a stretch of bars.
    struct MeterSpan: Sendable, Equatable {
        var signature: String
        var firstBar: Int
        var lastBar: Int
    }

    /// «Сыграть сразу» (v1.15 plan item 4): the first section and the Try chips that run over it, as music-core checked them.
    struct PlayNow: Sendable, Equatable {
        var section: String
        var chips: [String]
    }

    /// How much work the piece holds and where (v1.15 «Полоса работы», music-core's `PieceWork`): every word is music-core's.
    struct Work: Sendable, Equatable {
        /// A place of work: a numbered main one (1–3, in time order) or a smaller one (0), a dot on the strip.
        struct Place: Sendable, Equatable, Identifiable {
            var number: Int
            var onset: Double
            var end: Double
            var firstBar: Int
            var lastBar: Int
            /// Of "left", "right".
            var hands: [String]
            /// Some note's hand is the app's guess: the number and the dot are drawn dashed.
            var inferred: Bool
            /// «Такты 31–37».
            var bars: String
            /// «правая бежит тридцать вторыми вверх и обратно, около 10 нот в секунду».
            var what: String
            /// «середина B: правая, быстрые ноты · такты 31–37».
            var short: String
            /// «Ноты в такте 5 ещё не проверены.» where it holds recognised notes still to check; nil otherwise.
            var doubt: String?
            /// Where it sits in the form, «Середина раздела B» (also the doors lane's «Знакомство» line); empty without a form,
            /// where `bars` names it.
            var place = ""

            var id: Int { firstBar }
            var main: Bool { number > 0 }
        }

        /// "less", "one", "several", "smaller" or "even".
        var verdict: String
        /// The verdict's bold lead, «Учить меньше, чем кажется:», and the rest.
        var head: String
        var text: String
        /// False for notes heard in a recording: the strip is one tone and no repeats are claimed.
        var repeatsCounted: Bool
        var places: [Place]
        /// «Поменьше: такт 23 · правая, 2 прыжка; …»; empty for none.
        var smaller: String
        /// «Руки определены приложением, проверьте.», «Ноты услышаны в записи: повторы здесь не считаем.» where they apply.
        var caveats: [String]
        /// «Как посчитано».
        var basis: String
        /// The memo's line, «Работа: такты 31–37, 79–81 · 41 новый такт из 106»; empty for none.
        var memo: String

        /// The numbered places, in time order (also the doors lane's «Знакомство» line).
        var main: [Place] { places.filter(\.main) }
    }

    /// Where the piece builds to (music-core's `PieceDna.Peak`): the bars where its measures meet, and which.
    struct Peak: Sendable, Equatable {
        var firstBar: Int
        var lastBar: Int
        /// Of "highest", "busiest", "loudest".
        var why: [String]
        var text: String
    }

    struct Cadence: Sendable {
        var at: Double
        var full: Bool
        var bar = 0
        /// What the close is, in words, said when it is tapped.
        var explanation = ""

        /// The close by its phrase and kind, «Конец первой фразы A: полный каданс» (v1.15); the kind alone without a form.
        var title = ""

        /// «полный», «половинный»: the close's kind as the harmony lane and «Знакомство» name it.
        func kind(_ text: UIText) -> String { text[full ? "dna.cadFull" : "dna.cadHalf"] }
    }

    /// The circle of fifths of one section of the form, or of one key stretch (testing item 30).
    struct SectionCircle: Sendable, Identifiable {
        var id: String
        var label: String
        var onset: Double
        var end: Double
        /// The key of the stretch before, when this one is in another.
        var fromName: String?
        var circle: KeyCircle
        /// Why the circle is drawn as uncertain when its key and chords rest on recognised notes still to check (#352).
        var doubt: String? = nil
    }

    struct Level: Sendable {
        var bar: Int
        var value: Double
    }

    struct Span: Sendable {
        var bar: Int
        var low: Int
        var high: Int
    }

    var firstBar = 1
    var lastBar = 1
    /// The map in one line, read before any lane.
    var summary = ""
    var circles: [SectionCircle] = []
    /// Where each bar starts, in ticks, from the first bar to one past the last.
    var barStarts: [Double] = []
    var form: [FormSection] = []
    var ideasStatus = "notYet"
    var ideas: [Idea] = []
    var keys: [Key] = []
    var harmony: [Chord] = []
    var cadences: [Cadence] = []
    var density: [Level] = []
    var newMaterial: [Int] = []
    var register: [Span] = []
    var dynamics: [Level] = []
    /// The time signatures in bar order (v1.15); the tempo is the `tempo` answer's (`MapTempo`).
    var meter: [MeterSpan] = []
    /// The chords the piece is built on, the most held first.
    var mainChords: [MainChord] = []
    /// The harmony's moves, at most three, the sections' own first (v1.15 «Ходы гармонии»).
    var progressions: [Progression] = []
    /// Each form section's chords, by the section's id.
    var sectionHarmony: [SectionHarmony] = []
    /// «Сыграть сразу» on the first section; nil without a form.
    var playNow: PlayNow?
    /// How much work the piece holds and where (v1.15 «Полоса работы»); nil for a piece under 8 bars.
    var work: Work?
    /// Where the piece builds to (v1.15 «Где вершина»); nil where music-core names none.
    var peak: Peak?
    /// The piece's tempo, music-core's `tempo` answer read beside the map (`read`); nil until read or when refused.
    var tempo: MapTempo?
    /// The harmony scheme of each stretch of the form (v1.19 «Схема гармонии»); nil where music-core gives none.
    var harmonyMap: HarmonyMap?

    /// What the «Знакомство» line says of the piece (v1.15 plan item 4; read by the doors lane, the phrases from
    /// `PiecePhrases.units`): its sections, all its bars, and those that bring new material.
    var sectionCount: Int { form.count }
    var barCount: Int { max(0, lastBar - firstBar + 1) }
    var newBarCount: Int { newMaterial.count }
    /// Whether `newBarCount` may be said: false for notes heard in a recording, whose played repeats never match (music-core's
    /// `work.repeatsCounted`), and for a piece too short for the work strip. Read by the doors lane's «Знакомство» line
    /// (`PieceIntroStrip`).
    var repeatsCounted: Bool { work?.repeatsCounted ?? false }

    /// A function's letter on the map, T, S or D; empty for none.
    static func functionLetter(_ function: String, _ text: UIText) -> String {
        switch function {
        case "tonic": text["dna.fnT"]
        case "subdominant": text["dna.fnS"]
        case "dominant": text["dna.fnD"]
        default: ""
        }
    }

    /// A chord read out: "Am, i, tonic", its step and function left out where there is none.
    static func chordWords(_ symbol: String, _ degree: String, _ function: String, _ text: UIText) -> String {
        var name = symbol
        if !degree.isEmpty { name += ", \(degree)" }
        if function != "none" { name += ", \(text["dna.fnName.\(function)"])" }
        return name
    }

    /// The `dna` request the map is asked with: «Идеи по смыслу» (#582 item 15), the ideas by what they are in the music. It
    /// sends no "semitones": the map describes the piece as written, in any key shown (spec «Другая тональность» 4, E-key-16).
    static let request = #"{"ideas":"musical"}"#

    var start: Double { barStarts.first ?? 0 }
    var end: Double { barStarts.last ?? 0 }

    /// Where a tick lies along the map, from 0 at its start to 1 at its end.
    func fraction(of tick: Double) -> Double {
        let length = end - start
        guard length > 0 else { return 0 }
        return min(max((tick - start) / length, 0), 1)
    }

    /// The grid a dragged playhead goes to, as on the roll and the score: a sixteenth, 120 ticks at 480 to the quarter
    /// (playhead-drag.ts DRAG_GRID).
    static let dragGrid = 120.0

    /// The tick at a place along the map (0 its start, 1 its end) where the playhead is dragged and let go: inside the piece,
    /// on the nearest sixteenth counted from the start of the bar it lies in and no later than that bar's last one, as the
    /// roll's black handle goes (playhead-drag.ts snapTick; the map has no note starts to stand on besides). A whole tick.
    func tick(at fraction: Double) -> Double {
        let inside = min(start + min(max(fraction, 0), 1) * (end - start), max(start, end - 1))
        guard let index = barStarts.lastIndex(where: { $0 <= inside }), index + 1 < barStarts.count else { return inside.rounded() }
        let bar = barStarts[index]
        let last = max(0, ((barStarts[index + 1] - bar) / Self.dragGrid).rounded(.up) - 1)
        let steps = min(max(((inside - bar) / Self.dragGrid).rounded(), 0), last)
        return (bar + steps * Self.dragGrid).rounded()
    }

    /// Where a bar starts and ends, in ticks.
    func bar(_ number: Int) -> Range<Double>? {
        let index = number - firstBar
        guard index >= 0, index + 1 < barStarts.count else { return nil }
        return barStarts[index]..<barStarts[index + 1]
    }

    /// From the start of bar `first` to the end of bar `last`, in ticks.
    func span(_ first: Int, _ last: Int) -> Range<Double>? {
        guard let start = bar(first), let end = bar(last), end.upperBound > start.lowerBound else { return nil }
        return start.lowerBound..<end.upperBound
    }

    init() {}

    /// The map of `piece` with its tempo beside it, both read in one turn of music-core's thread; nil when the map is refused.
    static func read(piece: Int32, request: String? = nil) async -> DnaMap? {
        let (answer, tempo) = await MusicCore.run { (PieceCore(piece: piece).send(.dna, request), PieceCore(piece: piece).send(.tempo)) }
        var map = DnaMap(answer: answer)
        map?.tempo = MapTempo(answer: tempo)
        return map
    }

    init?(answer: String) {
        guard let object = facadeObject(answer), object["error"] == nil else { return nil }
        let harmonyLane = lane(object, "harmony")
        firstBar = int(object["firstBar"])
        lastBar = int(object["lastBar"])
        summary = object["summary"] as? String ?? ""
        circles = objects(object["circles"]).compactMap(SectionCircle.init(json:))
        barStarts = (object["barStarts"] as? [NSNumber] ?? []).map(\.doubleValue)
        form = objects(lane(object, "form")["sections"]).map(formSection)
        ideasStatus = lane(object, "ideas")["status"] as? String ?? "notYet"
        ideas = objects(lane(object, "ideas")["items"]).map(Idea.init(json:))
        keys = objects(lane(object, "keys")["spans"]).map(Key.init(json:))
        harmony = objects(harmonyLane["bars"]).map(Chord.init(json:))
        cadences = objects(harmonyLane["cadences"]).map(Cadence.init(json:))
        density = levels(lane(object, "density"))
        newMaterial = (lane(object, "newMaterial")["bars"] as? [NSNumber] ?? []).map(\.intValue)
        register = objects(lane(object, "register")["bars"]).map { Span(bar: int($0["bar"]), low: int($0["low"]), high: int($0["high"])) }
        dynamics = levels(lane(object, "dynamics"))
        meter = objects(lane(object, "meter")["spans"]).map {
            MeterSpan(signature: $0["signature"] as? String ?? "", firstBar: int($0["firstBar"]), lastBar: int($0["lastBar"]))
        }
        mainChords = objects(harmonyLane["main"]).map(MainChord.init(json:))
        progressions = objects(harmonyLane["progressions"]).map(Progression.init(json:))
        sectionHarmony = objects(harmonyLane["sections"]).map(SectionHarmony.init(json:))
        playNow = (object["playNow"] as? [String: Any]).map {
            PlayNow(section: $0["section"] as? String ?? "", chips: $0["chips"] as? [String] ?? [])
        }
        work = (object["work"] as? [String: Any]).map(Work.init(json:))
        peak = (object["peak"] as? [String: Any]).map(Peak.init(json:))
        // Typed where it is read whole (step B5): a field of the contract missing is told, not read as empty.
        harmonyMap = object["harmonyMap"] is [String: Any] ? FacadeAnswer.decode(HarmonyAnswer.self, answer, of: "dna")?.harmonyMap : nil
    }
}

// The `dna` answer read part by part: each part's own initializer over its JSON object, absent fields read as empty.

private func number(_ value: Any?) -> Double { (value as? NSNumber)?.doubleValue ?? 0 }
private func int(_ value: Any?) -> Int { (value as? NSNumber)?.intValue ?? 0 }
private func objects(_ value: Any?) -> [[String: Any]] { value as? [[String: Any]] ?? [] }
private func lane(_ object: [String: Any], _ name: String) -> [String: Any] { object[name] as? [String: Any] ?? [:] }
private func levels(_ lane: [String: Any]) -> [DnaMap.Level] {
    objects(lane["bars"]).map { DnaMap.Level(bar: int($0["bar"]), value: number($0["value"])) }
}

private func passage(_ value: Any?) -> DnaMap.Passage {
    let passage = value as? [String: Any] ?? [:]
    return DnaMap.Passage(onset: number(passage["onset"]), end: number(passage["end"]), firstBar: int(passage["firstBar"]), lastBar: int(passage["lastBar"]))
}

private func formSection(_ section: [String: Any]) -> FormSection {
    let at = passage(section["passage"])
    let selectable = section["selectable"] as? [String: Any]
    return FormSection(id: section["id"] as? String ?? "", label: section["label"] as? String ?? "", onset: at.onset, end: at.end,
                       firstBar: at.firstBar, lastBar: at.lastBar, sharesWith: section["sharesWith"] as? [String] ?? [],
                       selectableOnset: selectable.map { number($0["onset"]) } ?? at.onset,
                       selectableEnd: selectable.map { number($0["end"]) } ?? at.end)
}

private extension DnaMap.SectionCircle {
    init?(json entry: [String: Any]) {
        guard let drawn = entry["circle"] as? [String: Any], let circle = KeyCircle(circle: drawn) else { return nil }
        let at = passage(entry["passage"])
        self.init(id: entry["id"] as? String ?? "", label: entry["label"] as? String ?? "", onset: at.onset, end: at.end,
                  fromName: entry["fromName"] as? String, circle: circle, doubt: entry["doubt"] as? String)
    }
}

private extension DnaMap.Idea {
    init(json idea: [String: Any]) {
        let at = passage(idea["passage"])
        let marks = objects(idea["occurrences"]).map { mark in
            let place = passage(mark["passage"])
            return DnaMap.Mark(kind: mark["kind"] as? String ?? "exact", onset: place.onset, end: place.end, firstBar: place.firstBar, lastBar: place.lastBar)
        }
        self.init(id: idea["id"] as? String ?? "", title: idea["title"] as? String ?? "", summary: idea["summary"] as? String ?? "",
                  fromSelection: idea["fromSelection"] as? Bool ?? false, onset: at.onset, end: at.end, marks: marks,
                  name: idea["name"] as? String ?? "")
    }
}

private extension DnaMap.Key {
    init(json key: [String: Any]) {
        let at = passage(key["passage"])
        let mode = (key["key"] as? [String: Any])?["mode"] as? String
        self.init(label: key["label"] as? String ?? "", minor: mode == "minor",
                  inferred: (key["modeInferred"] as? Bool ?? false) || (key["keyInferred"] as? Bool ?? false), onset: at.onset, end: at.end,
                  doubt: key["doubt"] as? String, firstBar: at.firstBar)
    }
}

private extension DnaMap.Chord {
    init(json chord: [String: Any]) {
        self.init(bar: int(chord["bar"]), symbol: chord["symbol"] as? String ?? "", clear: chord["clear"] as? Bool ?? true,
                  degree: chord["degree"] as? String ?? "", function: chord["function"] as? String ?? "none", doubt: chord["doubt"] as? String)
    }
}

private extension DnaMap.Cadence {
    init(json cadence: [String: Any]) {
        self.init(at: number(cadence["at"]), full: (cadence["kind"] as? String) == "full", bar: int(cadence["bar"]),
                  explanation: cadence["explanation"] as? String ?? "", title: cadence["title"] as? String ?? "")
    }
}

private extension DnaMap.MainChord {
    init(json chord: [String: Any]) {
        self.init(symbol: chord["symbol"] as? String ?? "", degree: chord["degree"] as? String ?? "",
                  function: chord["function"] as? String ?? "none", bars: (chord["bars"] as? [NSNumber] ?? []).map(\.intValue))
    }
}

private extension DnaMap.Progression {
    init(json progression: [String: Any]) {
        self.init(symbols: progression["symbols"] as? String ?? "", steps: progression["steps"] as? String ?? "",
                  line: progression["line"] as? String ?? "", sections: progression["sections"] as? [String] ?? [],
                  passages: objects(progression["passages"]).map { passage($0) })
    }
}

private extension DnaMap.SectionHarmony {
    init(json section: [String: Any]) {
        self.init(id: section["id"] as? String ?? "", clear: section["clear"] as? Bool ?? false,
                  main: objects(section["main"]).map(DnaMap.MainChord.init(json:)),
                  stands: (section["stands"] as? [String: Any]).map(DnaMap.Progression.init(json:)))
    }
}

private extension DnaMap.Work {
    init(json work: [String: Any]) {
        self.init(verdict: work["verdict"] as? String ?? "even", head: work["head"] as? String ?? "", text: work["text"] as? String ?? "",
                  repeatsCounted: work["repeatsCounted"] as? Bool ?? false, places: objects(work["places"]).map(Place.init(json:)),
                  smaller: work["smaller"] as? String ?? "", caveats: work["caveats"] as? [String] ?? [], basis: work["basis"] as? String ?? "",
                  memo: work["memo"] as? String ?? "")
    }
}

private extension DnaMap.Work.Place {
    init(json place: [String: Any]) {
        let at = passage(place["passage"])
        self.init(number: int(place["number"]), onset: at.onset, end: at.end, firstBar: at.firstBar, lastBar: at.lastBar,
                  hands: place["hands"] as? [String] ?? [], inferred: place["inferred"] as? Bool ?? false,
                  bars: place["bars"] as? String ?? "", what: place["what"] as? String ?? "", short: place["short"] as? String ?? "",
                  doubt: place["doubt"] as? String, place: place["place"] as? String ?? "")
    }
}

private extension DnaMap.Peak {
    init(json peak: [String: Any]) {
        self.init(firstBar: int(peak["firstBar"]), lastBar: int(peak["lastBar"]), why: peak["why"] as? [String] ?? [], text: peak["text"] as? String ?? "")
    }
}
