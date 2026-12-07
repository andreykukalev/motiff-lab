import SwiftUI

// The piece's memo (v1.15 plan item 3, «Памятка пьесы»): the key, the metre and tempo, how the harmony moves (the main
// progressions, or the chords the piece is built on where none is heard again), the form in letters and where the work
// is, in words over music-core's `dna` and `tempo` answers; atop the Contents, and the first lines of the map's
// «Знакомство». Nothing here is worked out from the notes: that is music-core's.

/// The piece's tempo as music-core's `tempo` answer gives it (`TempoProfile`, contract 12): the usual tempo, whether the
/// app worked it out, and where it changes.
struct MapTempo: Sendable, Equatable {
    struct Change: Sendable, Equatable {
        var firstBar: Int
        var lastBar: Int
        /// The change in the player's language, as Insights says it.
        var text: String
    }

    /// Quarter notes a minute, rounded; nil when the piece gives no tempo at all.
    var quarterNotesPerMinute: Int?
    /// The tempo was worked out from a recording's notes rather than written.
    var inferred = false
    var changes: [Change] = []

    init(quarterNotesPerMinute: Int?, inferred: Bool = false, changes: [Change] = []) {
        self.quarterNotesPerMinute = quarterNotesPerMinute
        self.inferred = inferred
        self.changes = changes
    }

    /// The `tempo` answer: "usual" in tenths of a quarter note a minute, null for none; "changes" each with its bars and text.
    init?(answer: String) {
        guard let object = facadeObject(answer), object["error"] == nil else { return nil }
        quarterNotesPerMinute = (object["usual"] as? NSNumber).map { Int(($0.doubleValue / 10).rounded()) }
        inferred = object["inferred"] as? Bool ?? false
        changes = (object["changes"] as? [[String: Any]] ?? []).map {
            Change(firstBar: ($0["firstBar"] as? NSNumber)?.intValue ?? 0, lastBar: ($0["lastBar"] as? NSNumber)?.intValue ?? 0,
                   text: $0["text"] as? String ?? "")
        }
    }
}

/// The memo's words: each part of the piece in one short string, empty where music-core states nothing.
struct PieceMemo: Equatable {
    /// «ля минор», or «ля минор → до мажор → ля минор» where the key changes.
    var key: String
    /// «3/8», or «3/4 → 2/4» where the metre changes.
    var meter: String
    /// «♩ = 72», «♩ ≈ 72» when worked out from a recording; empty for none.
    var tempo: String
    /// The chords the piece is built on, each with its function's letter: «Am T», «E D», «C».
    var chords: [String]
    /// The harmony's moves, «Am → E → Am (T → D → T)» (Andrei 2026-12-07 20:54Z: a chord is heard after the one before);
    /// the memo shows these in place of the chords where music-core hears any.
    var progressions: [String]
    /// «A B A C A»; empty without a form.
    var form: String
    /// Where the work is, music-core's line: «Работа: середина B (31–37), конец C (79–81) · новых тактов 41 из 106» (v1.15);
    /// empty for none, and on a guitar version, whose hands are not the piano's the places are measured in (E-map-11).
    var work: String

    init(map: DnaMap, text: UIText, guitar: Bool = false) {
        key = Self.joined(map.keys.map { $0.name(text) })
        meter = Self.joined(map.meter.map(\.signature))
        let inferred = map.tempo?.inferred ?? false
        tempo = map.tempo?.quarterNotesPerMinute.map { text.format(inferred ? "map.tempoAbout" : "map.tempo", String($0)) } ?? ""
        chords = map.mainChords.map { chord in
            let letter = DnaMap.functionLetter(chord.function, text)
            return letter.isEmpty ? chord.symbol : "\(chord.symbol) \(letter)"
        }
        progressions = map.progressions.map { "\($0.symbols) (\($0.steps))" }
        form = map.form.map(\.label).joined(separator: " ")
        work = guitar ? "" : map.work?.memo ?? ""
    }

    /// Key, metre and tempo in one line: «ля минор · 3/8 · ♩ = 72».
    var heading: String {
        [key, meter, tempo].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// The memo in one line for the piece's «Продолжить» card (`PieceMemoLines`): the opening key and metre and the main
    /// progression, «ля минор · 3/8 · Am → E → Am», or the chords the piece is built on where none is heard again, «Am E C».
    static func line(_ map: DnaMap, _ text: UIText) -> String {
        [map.keys.first?.name(text) ?? "", map.meter.first?.signature ?? "",
         map.progressions.first?.symbols ?? map.mainChords.map(\.symbol).joined(separator: " ")]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    /// The names in order, a name repeated at once left out: the stretches of one key or metre read as one.
    private static func joined(_ names: [String]) -> String {
        var shown: [String] = []
        for name in names where !name.isEmpty && name != shown.last { shown.append(name) }
        return shown.joined(separator: " → ")
    }
}

/// The memo atop the Contents (v1.15 plan item 3): the piece in three lines and «Вся карта», which opens the map. Without a
/// map read yet it is not shown; a part music-core states nothing about is left out.
struct PieceMemoView: View {
    let memo: PieceMemo
    let text: UIText
    /// «Вся карта»: the Contents close for the piece's map.
    let openMap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text["map.memo"]).overline().accessibilityAddTraits(.isHeader)
            if !memo.heading.isEmpty {
                Text(memo.heading).dsType(.heading).fixedSize(horizontal: false, vertical: true)
            }
            if !memo.progressions.isEmpty {
                Text(text.format("map.memoProgressions", memo.progressions.joined(separator: "; ")))
                    .dsType(.label)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !memo.chords.isEmpty {
                Text(text.format("map.memoChords", memo.chords.joined(separator: " · ")))
                    .dsType(.label)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !memo.form.isEmpty {
                Text(text.format("map.memoForm", memo.form)).dsType(.label).foregroundStyle(Color.ds("ink-2"))
            }
            if !memo.work.isEmpty {
                Text(memo.work).dsType(.label).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
            }
            Button(text["map.whole"], action: openMap)
                .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
        }
        .padding(CGFloat.ds("s-3"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .accessibilityElement(children: .contain)
    }
}
