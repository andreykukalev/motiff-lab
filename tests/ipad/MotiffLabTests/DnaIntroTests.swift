import XCTest

@testable import MotiffLab

/// The piece map's «Знакомство» and «Сыграть сразу» and the Contents' memo (v1.15 plan items 3 and 4): words over
/// music-core's `dna` and `tempo` answers only, and entries only where music-core says the way runs (E-map-1 to 3).
final class DnaIntroTests: XCTestCase {
    private let text = UIText(language: "en")

    private func section(_ id: String, _ label: String, bars: ClosedRange<Int>) -> FormSection {
        let onset = Double((bars.lowerBound - 1) * 1440)
        let end = Double(bars.upperBound * 1440)
        return FormSection(id: id, label: label, onset: onset, end: end, firstBar: bars.lowerBound, lastBar: bars.upperBound,
                           sharesWith: [], selectableOnset: onset, selectableEnd: min(end, onset + 5760))
    }

    private func idea(_ id: String, fromSelection: Bool, _ onset: Double, _ end: Double) -> DnaMap.Idea {
        DnaMap.Idea(id: id, title: "Idea \(id)", summary: "Heard twice", fromSelection: fromSelection, onset: onset, end: end, marks: [])
    }

    /// A map as music-core answers it for a piece of two sections in A minor, 3/4 then 2/4.
    private func map(chips: [String]) -> DnaMap {
        var map = DnaMap()
        map.firstBar = 1
        map.lastBar = 12
        map.form = [section("section_1", "A", bars: 1...8), section("section_2", "B", bars: 9...12)]
        map.newMaterial = [1, 2, 3, 4, 9, 10]
        map.meter = [.init(signature: "3/4", firstBar: 1, lastBar: 8), .init(signature: "2/4", firstBar: 9, lastBar: 12)]
        map.keys = [
            DnaMap.Key(label: "A minor", minor: true, inferred: false, onset: 0, end: 5760),
            DnaMap.Key(label: "C major", minor: false, inferred: false, onset: 5760, end: 8640),
            DnaMap.Key(label: "C major", minor: false, inferred: false, onset: 8640, end: 11520),
        ]
        map.mainChords = [
            .init(symbol: "Am", degree: "i", function: "tonic", bars: [1, 2, 5, 6]),
            .init(symbol: "E", degree: "V", function: "dominant", bars: [3, 4]),
            .init(symbol: "C", degree: "III", function: "none", bars: [9]),
        ]
        map.playNow = .init(section: "section_1", chips: chips)
        map.ideas = [idea("selection", fromSelection: true, 2880, 4320), idea("idea_1", fromSelection: false, 0, 1440)]
        return map
    }

    func testTheEntriesAreTheChipsMusicCoreRunsOverTheFirstSectionThenTheMainMotif() {
        let entries = DnaIntro.entries(map(chips: ["v12.roots", "v12.octaves", "v12.fifth", "v2.held"]))
        XCTAssertEqual(entries.map(\.kind), [.bass, .bass, .bass, .chords, .motif], "the bass first (Andrei 18:29Z)")
        XCTAssertEqual(entries.map(\.id), ["v12.roots", "v12.octaves", "v12.fifth", "v2.held", "motif"])
        XCTAssertEqual(entries.first?.range, 0..<5760, "the part of section A a tap on it selects")
        XCTAssertEqual(entries.last?.range, 0..<1440, "the first idea music-core found, never the player's selection")
        XCTAssertNil(entries.last?.chip, "the motif plays as written")
    }

    /// E-map-1: where music-core lists no chip (the section's chords not clear, or every way refused), only the motif.
    func testWithNoChipOnlyTheMotifIsOffered() {
        let map = map(chips: [])
        XCTAssertEqual(DnaIntro.entries(map).map(\.kind), [.motif])
        XCTAssertEqual(DnaIntro.firstSection(map)?.label, "A", "named in «not read surely»")
        var unknown = self.map(chips: ["v6.simplify"])
        XCTAssertEqual(DnaIntro.entries(unknown).map(\.kind), [.motif], "a chip the map does not name is not offered")
        unknown.ideas = []
        XCTAssertEqual(DnaIntro.entries(unknown), [], "nothing to play: no block")
    }

    /// E-map-1: «chords not read surely» only where music-core says the section's chords are not clear; clear chords
    /// with every way refused (the bass already plays roots) say nothing false.
    func testTheChordsAreCalledUnsureOnlyWhereMusicCoreSaysSo() {
        var map = map(chips: [])
        XCTAssertNil(DnaIntro.chordsUnsure(map), "no word from music-core: nothing said")
        map.sectionHarmony = [.init(id: "section_1", clear: true, main: []), .init(id: "section_2", clear: false, main: [])]
        XCTAssertNil(DnaIntro.chordsUnsure(map), "clear chords, no way runs: no line")
        map.sectionHarmony[0].clear = false
        XCTAssertEqual(DnaIntro.chordsUnsure(map)?.label, "A")
        map.playNow = nil
        XCTAssertNil(DnaIntro.chordsUnsure(map), "no form: no section to name")
    }

    func testWithoutAFormThereIsNoSectionToPlayOver() {
        var map = map(chips: ["v12.roots"])
        map.playNow = nil
        XCTAssertNil(DnaIntro.firstSection(map))
        XCTAssertEqual(DnaIntro.entries(map).map(\.kind), [.motif])
    }

    func testAnEntryIsNamedShortBesideBassAndWholeForTheWayTried() {
        let map = map(chips: ["v12.roots", "v12.octaves", "v12.fifth", "v2.held"])
        let entries = DnaIntro.entries(map)
        XCTAssertEqual(entries.map { DnaIntro.label($0, map, text, short: true) }, ["one note", "octaves", "with the fifth", "Chords of section A", "Main motif"])
        XCTAssertEqual(DnaIntro.label(entries[1], map, text, short: false), "Bass: octaves", "the name of the trial in Insights")
        XCTAssertEqual(DnaIntro.label(entries[1], map, UIText(language: "ru"), short: false), "Бас: октавы")
        // E-map-13: the bass row by the section it runs over; the motif's bars after it, from music-core's original mark.
        XCTAssertEqual(DnaIntro.bassName(map, text), "Bass of section A:")
        XCTAssertEqual(DnaIntro.bassName(map, UIText(language: "ru")), "Бас раздела A:")
        var motif = idea("idea_1", fromSelection: false, 0, 1440)
        XCTAssertNil(DnaIntro.originalBars(motif), "no original marked: no bars said")
        motif.marks = [DnaMap.Mark(kind: "exact", onset: 5760, end: 7200, firstBar: 5, lastBar: 5),
                       DnaMap.Mark(kind: "original", onset: 0, end: 1440, firstBar: 1, lastBar: 1)]
        XCTAssertEqual(DnaIntro.originalBars(motif)?.first, 1)
        XCTAssertEqual(DnaIntro.originalBars(motif)?.last, 1)
    }

    /// «Где меняется» under «Другие ряды» (v1.19): the key's and the metre's later stretches that name another, music-core's
    /// tempo changes, in bar order, each with its bars.
    func testTheKeyMetreAndTempoChangesAreListedInBarOrder() throws {
        var map = map(chips: [])
        map.keys[1].firstBar = 5
        map.keys[2].firstBar = 7
        map.tempo = MapTempo(quarterNotesPerMinute: 72, changes: [MapTempo.Change(firstBar: 9, lastBar: 12, text: "Slower")])
        let expected: [DnaIntro.Change] = [
            DnaIntro.Change(words: "C major", firstBar: 5, lastBar: 5),
            DnaIntro.Change(words: "2/4 time", firstBar: 9, lastBar: 9),
            DnaIntro.Change(words: "Slower", firstBar: 9, lastBar: 12),
        ]
        XCTAssertEqual(DnaIntro.changes(map, text), expected, "C major twice in a row is one change")
        var one = map
        one.keys = [map.keys[0]]
        one.meter = [map.meter[0]]
        one.tempo = MapTempo(quarterNotesPerMinute: 72)
        XCTAssertEqual(DnaIntro.changes(one, text), [], "nothing changes: no point")
        let read = try XCTUnwrap(DnaMap(answer: #"{"firstBar": 1, "lastBar": 8, "keys": {"status": "ready", "spans": [{"label": "C major", "passage": {"onset": 0, "end": 1440, "firstBar": 5, "lastBar": 8}}]}}"#))
        XCTAssertEqual(read.keys.first?.firstBar, 5, "a key's first bar read from its passage")
    }

    /// The memo (plan item 3): a key or metre repeated at once reads as one, the chords with their functions' letters.
    func testTheMemoSaysThePieceInThreeLines() {
        var map = map(chips: [])
        map.tempo = MapTempo(quarterNotesPerMinute: 72)
        let memo = PieceMemo(map: map, text: text)
        XCTAssertEqual(memo.key, "A minor → C major")
        XCTAssertEqual(memo.meter, "3/4 → 2/4")
        XCTAssertEqual(memo.tempo, "♩ = 72")
        XCTAssertEqual(memo.heading, "A minor → C major · 3/4 → 2/4 · ♩ = 72")
        XCTAssertEqual(memo.chords, ["Am T", "E D", "C"])
        XCTAssertEqual(memo.progressions, [], "none heard again: the memo names the chords")
        XCTAssertEqual(memo.form, "A B")
    }

    /// v1.15 «Ходы гармонии» (Andrei 2026-12-07 20:54Z): music-core's progressions, each with its line and every place it is
    /// heard, and what each section stands on; the memo names them in place of the chords.
    func testTheMapReadsTheHarmonysMovesAndTheMemoNamesThem() throws {
        let map = try XCTUnwrap(DnaMap(answer: """
        {"firstBar": 1, "lastBar": 8, "harmony": {"main": [{"symbol": "Am", "degree": "i", "function": "tonic", "bars": [1, 3]}],
          "progressions": [{"chords": [], "symbols": "Am → E → Am", "steps": "T → D → T",
                            "line": "Section A stands on Am → E → Am · T → D → T · twice", "sections": ["section_1"],
                            "passages": [{"onset": 0, "end": 4320, "firstBar": 1, "lastBar": 3}, {"onset": 5760, "end": 10080, "firstBar": 5, "lastBar": 7}]}],
          "sections": [{"id": "section_1", "clear": true, "main": [], "stands": {"symbols": "Am → E → Am", "steps": "T → D → T", "line": "Section A stands on Am → E → Am · T → D → T · twice", "sections": ["section_1"], "passages": []}},
                       {"id": "section_2", "clear": false, "main": [], "stands": null}],
          "cadences": [{"bar": 4, "at": 4000, "kind": "full", "explanation": "Bar 4 · Am. A full close.", "title": "End of the first phrase of A: full close"}]},
         "ideas": {"items": [{"id": "idea_1", "title": "Theme · bars 1–4", "name": "Theme", "summary": "The piece's first phrase.", "fromSelection": false,
                              "passage": {"onset": 0, "end": 5760}, "occurrences": [{"kind": "original", "passage": {"onset": 0, "end": 5760, "firstBar": 1, "lastBar": 4}}]}]}}
        """))
        let progression = try XCTUnwrap(map.progressions.first)
        XCTAssertEqual(progression.line, "Section A stands on Am → E → Am · T → D → T · twice")
        XCTAssertEqual(progression.passages.map(\.firstBar), [1, 5])
        XCTAssertEqual(progression.passages.first, DnaMap.Passage(onset: 0, end: 4320, firstBar: 1, lastBar: 3), "heard once where it is first heard")
        XCTAssertEqual(map.sectionHarmony.map { $0.stands?.symbols }, ["Am → E → Am", nil])
        XCTAssertEqual(map.cadences.first?.title, "End of the first phrase of A: full close")
        XCTAssertEqual(map.ideas.first?.name, "Theme")
        XCTAssertEqual(map.ideas.first?.marks.first?.firstBar, 1)
        let memo = PieceMemo(map: map, text: text)
        XCTAssertEqual(memo.progressions, ["Am → E → Am (T → D → T)"])
        XCTAssertEqual(memo.chords, ["Am T"], "kept for a piece where no progression is heard again")
        XCTAssertEqual(text.format("map.memoProgressions", memo.progressions[0]), "Harmony: Am → E → Am (T → D → T)")
        let numbered = try XCTUnwrap(DnaMap(answer: #"{"firstBar": 1, "lastBar": 4, "ideas": {"items": [{"id": "idea_1", "title": "Idea 1 · bar 1"}]}}"#))
        XCTAssertEqual(numbered.ideas.first?.name, "", "an idea music-core names only by number: its title is said")
    }

    /// E-memo-1: what music-core states nothing about is left out, never a guess; a tempo worked out says «≈».
    func testTheMemoLeavesOutWhatIsNotKnown() {
        var map = DnaMap()
        map.keys = [DnaMap.Key(label: "A minor", minor: true, inferred: true, onset: 0, end: 1440)]
        map.tempo = MapTempo(quarterNotesPerMinute: 80, inferred: true)
        let memo = PieceMemo(map: map, text: text)
        XCTAssertEqual(memo.heading, "A minor, assumed · ♩ ≈ 80")
        XCTAssertEqual(memo.chords, [])
        XCTAssertEqual(memo.form, "")
        map.tempo = MapTempo(quarterNotesPerMinute: nil)
        XCTAssertEqual(PieceMemo(map: map, text: text).tempo, "", "no tempo given")
    }

    func testTheTempoAnswerIsReadInQuarterNotesAMinute() throws {
        let tempo = try XCTUnwrap(MapTempo(answer: #"{"inferred": false, "usual": 723, "changes": [{"firstBar": 9, "lastBar": 12, "text": "Slower"}]}"#))
        XCTAssertEqual(tempo.quarterNotesPerMinute, 72, "tenths, rounded")
        XCTAssertEqual(tempo.changes, [MapTempo.Change(firstBar: 9, lastBar: 12, text: "Slower")])
        XCTAssertNil(MapTempo(answer: #"{"inferred": false, "usual": null, "changes": []}"#)?.quarterNotesPerMinute)
        XCTAssertNil(MapTempo(answer: #"{"error": {"code": "unavailable"}}"#), "a refusal is no tempo")
    }

    /// Through music-core on the kit's piece: the metre, the chords the piece and each section are built on, and the Try
    /// chips music-core checked to run over the first section, read with the tempo beside the map.
    func testThePieceMapReadsTheMetreTheMainChordsAndWhatToPlayAtOnce() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let opened = try XCTUnwrap(facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: #"{"language": "en"}"#)))
        let piece = Int32(opened["piece"] as? Int ?? 0)
        defer { MusicCore.close(piece: piece) }
        let read = await DnaMap.read(piece: piece, request: DnaMap.request)
        let map = try XCTUnwrap(read)
        XCTAssertEqual(map.meter, [DnaMap.MeterSpan(signature: "3/8", firstBar: map.firstBar, lastBar: map.lastBar)])
        let main = try XCTUnwrap(map.mainChords.first)
        XCTAssertEqual(main.symbol, "Am")
        XCTAssertEqual(main.function, "tonic")
        XCTAssertLessThanOrEqual(map.mainChords.count, 6)
        XCTAssertEqual(map.sectionHarmony.map(\.id), map.form.map(\.id), "a section's chords for each section of the form")
        XCTAssertEqual(map.playNow?.section, map.form.first?.id)
        XCTAssertEqual(map.playNow?.chips, ["v12.roots", "v12.octaves", "v12.fifth", "v2.held"])
        XCTAssertNotNil(map.tempo, "the tempo answer read beside the map")
        XCTAssertEqual(DnaIntro.entries(map).last?.kind, .motif)
        // The kit's piece: 14 new bars of 97; the right hand jumps once each in four places, smaller ones, no main place; its
        // highest notes and its busiest bars never meet, so no peak is named.
        let work = try XCTUnwrap(map.work)
        XCTAssertEqual(work.verdict, "less")
        XCTAssertEqual(work.head, "Less to learn than it seems:")
        XCTAssertEqual(work.places.map(\.firstBar), [21, 43, 65, 87])
        XCTAssertEqual(work.main, [], "one jump each: dots, no numbers")
        XCTAssertEqual(work.smaller, "Smaller: end of B: right, 1 jump · bar 21; end of B: right, 1 jump · bar 43; end of B: right, 1 jump · bar 65; end of B: right, 1 jump · bar 87")
        XCTAssertEqual(work.places.first?.place, "End of section B, before A returns", "named by its role in the form (Andrei 20:53Z)")
        // The harmony's moves: the A sections stand on i–V–i; the first close by its phrase.
        XCTAssertEqual(map.progressions.map(\.line), ["Sections A and A′ stand on Am → E → Am · T → D → T · 9 times"])
        XCTAssertEqual(map.sectionHarmony.first?.stands?.symbols, "Am → E → Am")
        XCTAssertEqual(map.cadences.first?.title, "End of the first phrase of A: half close")
        XCTAssertTrue(map.repeatsCounted)
        XCTAssertNil(map.peak)
    }

    /// v1.15 «Где музыка выдыхает»: a list shows three, then «ещё N» opens it whole (E-map-5).
    func testAPointShowsThreeThenHowManyMore() {
        XCTAssertEqual(DnaIntro.shown([1, 2, 3, 4, 5], open: false).items, [1, 2, 3])
        XCTAssertEqual(DnaIntro.shown([1, 2, 3, 4, 5], open: false).more, 2)
        XCTAssertEqual(DnaIntro.shown([1, 2, 3, 4, 5], open: true).items, [1, 2, 3, 4, 5], "opened: all, no «ещё»")
        XCTAssertEqual(DnaIntro.shown([1, 2, 3, 4, 5], open: true).more, 0)
        XCTAssertEqual(DnaIntro.shown([1, 2, 3], open: false).more, 0, "three fit: no «ещё 0»")
        XCTAssertEqual(text.format("map.more", "2"), "2 more")
        XCTAssertEqual(UIText(language: "ru").format("map.more", "2"), "ещё 2")
    }

    /// The work strip as music-core answers it (v1.15 «Полоса работы»): its verdict, its places numbered or not, each with
    /// its bars, words and doubt, what to doubt, the memo's line; the peak under it. A place selects its whole bars (E-map-7).
    func testTheMapReadsTheWorkStrip() throws {
        let map = try XCTUnwrap(DnaMap(answer: """
        {"firstBar": 1, "lastBar": 4, "barStarts": [0, 1920, 3840, 5760, 7680], "newMaterial": {"bars": [1, 2]},
         "work": {"verdict": "one", "head": "The work is in one place:", "text": "the left hand jumps in bars 2–3. 1 smaller place besides.",
                  "repeatsCounted": false,
                  "places": [{"number": 1, "passage": {"onset": 1920, "end": 5000, "firstBar": 2, "lastBar": 3}, "hands": ["left"],
                              "kinds": ["leaps", "travel"], "count": 6, "inferred": true, "bars": "Bars 2–3",
                              "what": "left hand: 4 jumps, the widest an octave and a minor 6th", "short": "bars 2–3 · left, 4 jumps",
                              "doubt": "The notes in bar 3 are still to check.", "place": "Middle of section A"},
                             {"number": 0, "passage": {"onset": 6000, "end": 6240, "firstBar": 4, "lastBar": 4}, "hands": ["right"],
                              "kinds": ["leaps"], "count": 1, "inferred": false, "bars": "Bar 4", "what": "right hand: a jump of an octave",
                              "short": "bar 4 · right, 1 jump"}],
                  "smaller": "Smaller: bar 4 · right, 1 jump",
                  "caveats": ["The hands were worked out by the app: check them.", "The notes were heard in a recording, so repeats are not counted here."],
                  "basis": "Counted: …", "memo": "Work: bars 2–3"},
         "peak": {"firstBar": 3, "lastBar": 4, "why": ["highest", "busiest"], "text": "The peak: the highest notes and the busiest stretch of the piece meet here, bars 3–4."}}
        """))
        let work = try XCTUnwrap(map.work)
        XCTAssertEqual(work.main.map(\.number), [1])
        XCTAssertEqual(work.places[0], DnaMap.Work.Place(number: 1, onset: 1920, end: 5000, firstBar: 2, lastBar: 3, hands: ["left"], inferred: true,
                                                        bars: "Bars 2–3", what: "left hand: 4 jumps, the widest an octave and a minor 6th",
                                                        short: "bars 2–3 · left, 4 jumps", doubt: "The notes in bar 3 are still to check.",
                                                        place: "Middle of section A"))
        XCTAssertEqual(DnaWork.said(work.places[0]), "Middle of section A: left hand: 4 jumps, the widest an octave and a minor 6th, Bars 2–3",
                       "its role first, its bars after (Andrei 20:53Z)")
        XCTAssertEqual(work.places[1].place, "", "no form: the bars name it")
        XCTAssertEqual(DnaWork.said(work.places[1]), "Bar 4 · right hand: a jump of an octave")
        XCTAssertNil(work.places[1].doubt)
        XCTAssertFalse(work.places[1].main)
        XCTAssertFalse(map.repeatsCounted, "notes heard: the new bars are not claimed (the doors lane's line reads this)")
        XCTAssertEqual(PieceMemo(map: map, text: text).work, "Work: bars 2–3")
        XCTAssertEqual(PieceMemo(map: map, text: text, guitar: true).work, "", "E-map-11: the places are the piano's hands")
        XCTAssertEqual(map.peak?.why, ["highest", "busiest"])
        XCTAssertEqual(map.span(2, 3), 1920..<5760, "a place selects its whole bars")
        XCTAssertNil(map.span(4, 9), "a bar the map does not hold: nothing to select")
        let short = try XCTUnwrap(DnaMap(answer: #"{"firstBar": 1, "lastBar": 4, "work": null, "peak": null}"#))
        XCTAssertNil(short.work, "under 8 bars: no strip")
        XCTAssertFalse(short.repeatsCounted)
        XCTAssertNil(short.peak)
    }

    /// The strip's cells (E-map-9): a bar per cell with a point's gap while bars are 4 points wide or more, run together on a
    /// long piece; one tone where repeats are not counted; the letters thinned where they would crowd.
    func testTheWorkStripsCellsStayReadableAtAnyLength() {
        var map = DnaMap()
        map.firstBar = 0
        map.lastBar = 9
        map.barStarts = (0...10).map { Double($0 * 1440) }
        map.newMaterial = [0, 1, 5]
        let wide = DnaWork.cells(map, width: 500, toned: true)
        XCTAssertEqual(wide.new.count, 3)
        XCTAssertEqual(wide.repeated.count, 7)
        XCTAssertEqual(wide.new[0], CGRect(x: 0, y: 0, width: 49, height: DnaWork.cellHeight), "a pickup bar 0 is a cell too; a point's gap")
        XCTAssertEqual(DnaWork.cells(map, width: 30, toned: true).new[0].width, 3, "3 points a bar: no gap")
        XCTAssertEqual(DnaWork.cells(map, width: 500, toned: false).new, [], "heard: one tone")
        XCTAssertEqual(DnaWork.cells(map, width: 500, toned: false).repeated.count, 10)

        var long = DnaMap()
        long.lastBar = 300
        long.barStarts = (0...300).map { Double($0 * 1920) }
        long.form = [section("a", "A", bars: 1...8), section("b", "B", bars: 9...10), section("c", "C", bars: 41...200)]
        let cells = DnaWork.cells(long, width: 536, toned: true)
        XCTAssertEqual(cells.new.count + cells.repeated.count, 300, "300 bars on an iPad mini: every bar, no gaps")
        XCTAssertEqual(cells.repeated.last.map { $0.maxX.rounded() }, 536)
        XCTAssertEqual(DnaWork.letters(long, width: 536).map(\.label), ["A", "C"], "B would crowd A")
    }

    /// E-map-10: the numbers of places close together on the strip are moved apart and kept inside it.
    func testTheNumbersOfPlacesCloseTogetherAreMovedApart() {
        XCTAssertEqual(DnaWork.spread([100, 300], width: 500, size: 22), [100, 300], "apart already: where they are")
        XCTAssertEqual(DnaWork.spread([100, 110, 120], width: 500, size: 22), [100, 144, 188])
        XCTAssertEqual(DnaWork.spread([5], width: 500, size: 22), [22], "inside at the start")
        XCTAssertEqual(DnaWork.spread([480, 490, 495], width: 500, size: 22), [390, 434, 478], "inside at the end")
    }

    /// What the doors lane's «Знакомство» line counts.
    func testTheMapCountsSectionsBarsAndNewBars() {
        let map = map(chips: [])
        XCTAssertEqual(map.sectionCount, 2)
        XCTAssertEqual(map.barCount, 12)
        XCTAssertEqual(map.newBarCount, 6)
        XCTAssertEqual(DnaMap().barCount, 1, "an empty map reads bar 1 to 1")
    }
}
