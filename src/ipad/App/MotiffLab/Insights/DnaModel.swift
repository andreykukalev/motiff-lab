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
    }

    struct Key: Sendable {
        var label: String
        var minor: Bool
        var inferred: Bool
        var onset: Double
        var end: Double
        /// Where the recognised notes still to check are when the key is read from them (#352); nil otherwise.
        var doubt: String? = nil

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

    /// A section's chords: the ones it is built on, and whether they are read surely enough to play over.
    struct SectionHarmony: Sendable, Equatable {
        var id: String
        var clear: Bool
        var main: [MainChord]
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
            /// «правая рука: самые быстрые ноты пьесы, около 10 в секунду».
            var what: String
            /// «такт 23 · правая, 2 прыжка».
            var short: String
            /// «Ноты в такте 5 ещё не проверены.» where it holds recognised notes still to check; nil otherwise.
            var doubt: String?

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
        /// The memo's line, «Работа: такты 31–37, 79–81 · новых тактов 41 из 106»; empty for none.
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

    /// What the «Знакомство» line says of the piece (v1.15 plan item 4; read by the doors lane, the phrases from
    /// `PiecePhrases.units`): its sections, all its bars, and those that bring new material.
    var sectionCount: Int { form.count }
    var barCount: Int { max(0, lastBar - firstBar + 1) }
    var newBarCount: Int { newMaterial.count }
    /// Whether `newBarCount` may be said: false for notes heard in a recording, whose played repeats never match (music-core's
    /// `work.repeatsCounted`), and for a piece too short for the work strip.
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
        func number(_ value: Any?) -> Double { (value as? NSNumber)?.doubleValue ?? 0 }
        func int(_ value: Any?) -> Int { (value as? NSNumber)?.intValue ?? 0 }
        func passage(_ value: Any?) -> (Double, Double, Int, Int) {
            let passage = value as? [String: Any] ?? [:]
            return (number(passage["onset"]), number(passage["end"]), int(passage["firstBar"]), int(passage["lastBar"]))
        }
        func lane(_ name: String) -> [String: Any] { object[name] as? [String: Any] ?? [:] }
        func levels(_ name: String) -> [Level] {
            (lane(name)["bars"] as? [[String: Any]] ?? []).map { Level(bar: int($0["bar"]), value: number($0["value"])) }
        }

        firstBar = int(object["firstBar"])
        lastBar = int(object["lastBar"])
        summary = object["summary"] as? String ?? ""
        circles = (object["circles"] as? [[String: Any]] ?? []).compactMap { entry in
            guard let drawn = entry["circle"] as? [String: Any], let circle = KeyCircle(circle: drawn) else { return nil }
            let (onset, end, _, _) = passage(entry["passage"])
            return SectionCircle(id: entry["id"] as? String ?? "", label: entry["label"] as? String ?? "", onset: onset, end: end,
                          fromName: entry["fromName"] as? String, circle: circle, doubt: entry["doubt"] as? String)
        }
        barStarts = (object["barStarts"] as? [NSNumber] ?? []).map(\.doubleValue)
        form = (lane("form")["sections"] as? [[String: Any]] ?? []).map { section in
            let (onset, end, first, last) = passage(section["passage"])
            let selectable = section["selectable"] as? [String: Any]
            return FormSection(id: section["id"] as? String ?? "", label: section["label"] as? String ?? "", onset: onset, end: end,
                           firstBar: first, lastBar: last, sharesWith: section["sharesWith"] as? [String] ?? [],
                           selectableOnset: selectable.map { number($0["onset"]) } ?? onset,
                           selectableEnd: selectable.map { number($0["end"]) } ?? end)
        }
        ideasStatus = lane("ideas")["status"] as? String ?? "notYet"
        ideas = (lane("ideas")["items"] as? [[String: Any]] ?? []).map { idea in
            let (onset, end, _, _) = passage(idea["passage"])
            let marks = (idea["occurrences"] as? [[String: Any]] ?? []).map { mark in
                let (onset, end, first, last) = passage(mark["passage"])
                return Mark(kind: mark["kind"] as? String ?? "exact", onset: onset, end: end, firstBar: first, lastBar: last)
            }
            return Idea(id: idea["id"] as? String ?? "", title: idea["title"] as? String ?? "", summary: idea["summary"] as? String ?? "",
                        fromSelection: idea["fromSelection"] as? Bool ?? false, onset: onset, end: end, marks: marks)
        }
        keys = (lane("keys")["spans"] as? [[String: Any]] ?? []).map { key in
            let (onset, end, _, _) = passage(key["passage"])
            let mode = (key["key"] as? [String: Any])?["mode"] as? String
            return Key(label: key["label"] as? String ?? "", minor: mode == "minor",
                       inferred: (key["modeInferred"] as? Bool ?? false) || (key["keyInferred"] as? Bool ?? false), onset: onset, end: end,
                       doubt: key["doubt"] as? String)
        }
        harmony = (lane("harmony")["bars"] as? [[String: Any]] ?? []).map {
            Chord(bar: int($0["bar"]), symbol: $0["symbol"] as? String ?? "", clear: $0["clear"] as? Bool ?? true,
                  degree: $0["degree"] as? String ?? "", function: $0["function"] as? String ?? "none", doubt: $0["doubt"] as? String)
        }
        cadences = (lane("harmony")["cadences"] as? [[String: Any]] ?? []).map {
            Cadence(at: number($0["at"]), full: ($0["kind"] as? String) == "full", bar: int($0["bar"]),
                    explanation: $0["explanation"] as? String ?? "")
        }
        density = levels("density")
        newMaterial = (lane("newMaterial")["bars"] as? [NSNumber] ?? []).map(\.intValue)
        register = (lane("register")["bars"] as? [[String: Any]] ?? []).map {
            Span(bar: int($0["bar"]), low: int($0["low"]), high: int($0["high"]))
        }
        dynamics = levels("dynamics")
        meter = (lane("meter")["spans"] as? [[String: Any]] ?? []).map {
            MeterSpan(signature: $0["signature"] as? String ?? "", firstBar: int($0["firstBar"]), lastBar: int($0["lastBar"]))
        }
        func chords(_ value: Any?) -> [MainChord] {
            (value as? [[String: Any]] ?? []).map {
                MainChord(symbol: $0["symbol"] as? String ?? "", degree: $0["degree"] as? String ?? "",
                          function: $0["function"] as? String ?? "none", bars: ($0["bars"] as? [NSNumber] ?? []).map(\.intValue))
            }
        }
        mainChords = chords(lane("harmony")["main"])
        sectionHarmony = (lane("harmony")["sections"] as? [[String: Any]] ?? []).map {
            SectionHarmony(id: $0["id"] as? String ?? "", clear: $0["clear"] as? Bool ?? false, main: chords($0["main"]))
        }
        playNow = (object["playNow"] as? [String: Any]).map {
            PlayNow(section: $0["section"] as? String ?? "", chips: $0["chips"] as? [String] ?? [])
        }
        work = (object["work"] as? [String: Any]).map { work in
            Work(verdict: work["verdict"] as? String ?? "even", head: work["head"] as? String ?? "", text: work["text"] as? String ?? "",
                 repeatsCounted: work["repeatsCounted"] as? Bool ?? false,
                 places: (work["places"] as? [[String: Any]] ?? []).map {
                     let (onset, end, first, last) = passage($0["passage"])
                     return Work.Place(number: int($0["number"]), onset: onset, end: end, firstBar: first, lastBar: last,
                                       hands: $0["hands"] as? [String] ?? [], inferred: $0["inferred"] as? Bool ?? false,
                                       bars: $0["bars"] as? String ?? "", what: $0["what"] as? String ?? "", short: $0["short"] as? String ?? "",
                                       doubt: $0["doubt"] as? String)
                 },
                 smaller: work["smaller"] as? String ?? "", caveats: work["caveats"] as? [String] ?? [], basis: work["basis"] as? String ?? "",
                 memo: work["memo"] as? String ?? "")
        }
        peak = (object["peak"] as? [String: Any]).map {
            Peak(firstBar: int($0["firstBar"]), lastBar: int($0["lastBar"]), why: $0["why"] as? [String] ?? [], text: $0["text"] as? String ?? "")
        }
    }
}
