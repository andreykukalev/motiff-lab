import XCTest

@testable import MotiffLab

/// The harmony scheme's reading and rules (v1.19 «Схема гармонии», lane scheme items 1 and 2): music-core's `harmonyMap`
/// read whole from the `dna` answer, and the screen's rules over it (which stretch shows, what is chosen first, the form
/// strip, what lights as the stretch plays, «По порядку», the keys of a move's step, the words read out). On the
/// mockups' numbers (`HarmonyMapFixture`) until music-core answers with its own.
final class HarmonySchemeTests: XCTestCase {
    private let russian = UIText(language: "ru")

    private func harmony(_ json: String) throws -> HarmonyMap {
        try JSONDecoder().decode(HarmonyMap.self, from: Data(json.utf8))
    }

    /// Für Elise's map as the fixture has it: three sections of 3/8 bars, A, B, A.
    private func eliseMap() throws -> DnaMap {
        var map = DnaMap()
        map.firstBar = 1
        map.lastBar = 48
        map.barStarts = (0...48).map { Double($0 * 720) }
        map.form = [section("section_1", "A", 1...24), section("section_2", "B", 25...36), section("section_3", "A", 37...48)]
        map.harmonyMap = try harmony(HarmonyMapFixture.elise)
        return map
    }

    private func section(_ id: String, _ label: String, _ bars: ClosedRange<Int>) -> FormSection {
        let onset = Double((bars.lowerBound - 1) * 720), end = Double(bars.upperBound * 720)
        return FormSection(id: id, label: label, onset: onset, end: end, firstBar: bars.lowerBound, lastBar: bars.upperBound,
                           sharesWith: [], selectableOnset: onset, selectableEnd: end)
    }

    // MARK: - Reading

    func testTheDnaAnswerIsReadWithItsHarmonyMapWhole() throws {
        let answer = #"{"firstBar":1,"lastBar":24,"barStarts":[0,720],"harmonyMap":"# + HarmonyMapFixture.elise + "}"
        let map = try XCTUnwrap(DnaMap(answer: answer))
        let read = try XCTUnwrap(map.harmonyMap)
        XCTAssertEqual(read.status, "ready")
        XCTAssertEqual(read.stretches.map(\.id), ["h1", "h2", "h3"])
        let a = read.stretches[0]
        XCTAssertEqual(a.chords.map(\.symbol), ["Am", "E", "C", "G"])
        XCTAssertEqual(a.chords.map(\.zone), ["home", "tension", "aside", "aside"])
        XCTAssertEqual(a.steps.first, HarmonyMap.Step(from: "c1", to: "c2", count: 5, move: "m1"))
        XCTAssertEqual(a.moves.first?.where, "Так 5 раз в разделе A и ещё в C.")
        XCTAssertEqual(a.moves.first?.hand, [[60, 64, 69], [59, 64, 68], [60, 64, 69]])
        XCTAssertEqual(a.order.count, 24)
        XCTAssertNil(a.descent, "a web has no beads")
        XCTAssertEqual(a.range, 0..<17_280)
        XCTAssertTrue(read.stretches[1].unclear)
        XCTAssertEqual(read.stretches[2].sameAs, "h1")
    }

    /// A field of the contract renamed, as a rename in C# would send it: told as a broken contract, and no scheme read.
    func testAFieldRenamedIsToldNotReadAsEmpty() throws {
        var reported: [String] = []
        FacadeAnswer.broken = { reported.append($0) }
        defer { FacadeAnswer.broken = FacadeAnswer.loud }
        let renamed = HarmonyMapFixture.elise.replacingOccurrences(of: "\"steps\":", with: "\"stepsRenamed\":")
        let map = try XCTUnwrap(DnaMap(answer: #"{"firstBar":1,"lastBar":24,"barStarts":[0,720],"harmonyMap":"# + renamed + "}"))
        XCTAssertNil(map.harmonyMap)
        XCTAssertTrue(reported.contains { $0.contains("steps") }, "\(reported)")
    }

    func testAnAnswerWithoutAHarmonyMapHasNone() throws {
        let map = try XCTUnwrap(DnaMap(answer: #"{"firstBar":1,"lastBar":2,"barStarts":[0,720,1440]}"#))
        XCTAssertNil(map.harmonyMap)
    }

    func testADescentIsReadWithItsBeads() throws {
        let stretch = try harmony(HarmonyMapFixture.chopin).stretches[0]
        XCTAssertTrue(stretch.isDescent)
        XCTAssertEqual(stretch.beads.count, 17)
        XCTAssertEqual(stretch.beads.filter { !$0.unsure && $0.symbol != nil }.compactMap(\.symbol),
                       ["Em", "E7", "Am7", "F♯m7♭5", "D7", "Dm7", "B7"])
    }

    // MARK: - Which stretch, what is chosen

    func testTheStretchShownIsTheChosenOneElseTheFirstWithAScheme() throws {
        let map = try harmony(HarmonyMapFixture.elise)
        XCTAssertEqual(HarmonyScheme.stretch(map, chosen: nil)?.id, "h1")
        XCTAssertEqual(HarmonyScheme.stretch(map, chosen: "h2")?.id, "h2", "an unclear stretch shows when chosen")
        XCTAssertEqual(HarmonyScheme.stretch(map, chosen: "gone")?.id, "h1")
        let unclearFirst = HarmonyMap(status: "partial", stretches: [map.stretches[1], map.stretches[0]])
        XCTAssertEqual(HarmonyScheme.stretch(unclearFirst, chosen: nil)?.id, "h1", "the first with a scheme")
        XCTAssertNil(HarmonyScheme.stretch(HarmonyMap(status: "notYet", stretches: map.stretches), chosen: nil), "E-scheme-1")
        XCTAssertNil(HarmonyScheme.stretch(nil, chosen: nil))
    }

    func testAStretchWithTheSameMaterialDrawsTheOthersScheme() throws {
        let map = try harmony(HarmonyMapFixture.elise)
        XCTAssertEqual(map.drawn(map.stretches[2]).id, "h1")
        XCTAssertEqual(map.drawn(map.stretches[0]).id, "h1")
    }

    func testTheCardShowsTheFirstMoveElseTheHeaviestChord() throws {
        let elise = try harmony(HarmonyMapFixture.elise).stretches[0]
        XCTAssertEqual(HarmonyScheme.choice(nil, in: elise), .move("m1"))
        XCTAssertEqual(HarmonyScheme.choice(.chord("c3"), in: elise), .chord("c3"), "the player's choice stays")
        let chopin = try harmony(HarmonyMapFixture.chopin).stretches[0]
        XCTAssertEqual(HarmonyScheme.choice(nil, in: chopin), .chord("e1"), "E-scheme-2: no move, the heaviest chord")
    }

    // MARK: - The form strip, the colours, the line

    func testTheStripHasEverySectionWithItsStretches() throws {
        let map = try eliseMap()
        let strip = HarmonyScheme.strip(map.form, try XCTUnwrap(map.harmonyMap))
        XCTAssertEqual(strip.map(\.section.label), ["A", "B", "A"])
        XCTAssertEqual(strip.map { $0.parts.map(\.id) }, [["h1"], ["h2"], ["h3"]])
        XCTAssertEqual(strip.map(\.bars), [24, 12, 12])
        let none = HarmonyScheme.strip(map.form, HarmonyMap(status: "partial", stretches: []))
        XCTAssertEqual(none.map(\.parts.count), [0, 0, 0], "a section without a scheme stays in the strip")
    }

    func testTheZonesTakeTheFunctionsColours() {
        XCTAssertEqual(HarmonyScheme.zones.map(HarmonyScheme.zoneColour), ["fn-t", "fn-s", "fn-d"])
        XCTAssertEqual(HarmonyScheme.zoneColour("somewhere"), "fn-s")
    }

    func testTheLineSaysTheStretchsKeyThenMetreAndTempo() throws {
        let stretch = try harmony(HarmonyMapFixture.elise).stretches[0]
        var map = DnaMap()
        map.keys = [DnaMap.Key(label: "A minor", minor: true, inferred: false, onset: 0, end: 5760)]
        map.meter = [.init(signature: "3/8", firstBar: 1, lastBar: 48)]
        map.tempo = MapTempo(quarterNotesPerMinute: 72)
        let line = HarmonyScheme.line(stretch, PieceMemo(map: map, text: russian), russian)
        XCTAssertEqual(line.shown, "ля минор · 3/8 · ♩ = 72")
        XCTAssertEqual(line.said, "Тональность: ля минор. Размер и темп: 3/8 · ♩ = 72")
    }

    // MARK: - Playing and «По порядку»

    func testTheBarSoundingAndTheStepIntoItAreLit() throws {
        let map = try eliseMap()
        let stretch = try XCTUnwrap(map.harmonyMap).stretches[0]
        // Bar 4 (E) after bar 3 (Am): the step Am → E.
        let lit = try XCTUnwrap(HarmonyScheme.lit(stretch, drawn: stretch, map, tick: 3 * 720 + 10))
        XCTAssertEqual(lit.cell, 3)
        XCTAssertEqual(lit.chord, "c2")
        XCTAssertEqual(lit.step, 0)
        // Bar 15, read unsure: its cell lights, no chord, no step.
        let unsure = try XCTUnwrap(HarmonyScheme.lit(stretch, drawn: stretch, map, tick: 14 * 720))
        XCTAssertEqual(unsure.cell, 14)
        XCTAssertNil(unsure.chord)
        XCTAssertNil(HarmonyScheme.lit(stretch, drawn: stretch, map, tick: 30 * 720), "outside the stretch")
    }

    func testTheStepIntoABarComesFromTheLastChordThatDiffers() throws {
        let order = try harmony(HarmonyMapFixture.elise).stretches[0].order
        XCTAssertNil(HarmonyScheme.step(into: 0, order), "a bar with no chord")
        XCTAssertNil(HarmonyScheme.step(into: 2, order), "the first chord: nothing before it")
        XCTAssertEqual(HarmonyScheme.step(into: 3, order)?.from, "c1")
        XCTAssertEqual(HarmonyScheme.step(into: 6, order)?.from, "c2", "over a bar without a chord")
        XCTAssertEqual(HarmonyScheme.step(into: 9, order)?.from, "c2", "Am held over two bars: still the step into it")
        XCTAssertNil(HarmonyScheme.step(into: 99, order))
    }

    func testAChoicePointsAtItsCells() throws {
        let map = try eliseMap()
        let stretch = try XCTUnwrap(map.harmonyMap).stretches[0]
        XCTAssertEqual(HarmonyScheme.cells(.move("m1"), stretch, drawn: stretch, map), [2, 3, 4], "the move's first place, bars 3–5")
        XCTAssertEqual(HarmonyScheme.cells(.chord("c3"), stretch, drawn: stretch, map), [10])
        XCTAssertEqual(HarmonyScheme.cells(nil, stretch, drawn: stretch, map), [])
        let chopin = try harmony(HarmonyMapFixture.chopin).stretches[0]
        var bars = DnaMap()
        bars.firstBar = 1
        bars.barStarts = (0...12).map { Double($0 * 1920) }
        XCTAssertEqual(HarmonyScheme.cells(.bead(8), chopin, drawn: chopin, bars), [3], "a bead's bar: 8 × 720 is in bar 4")
    }

    func testATouchOnTheRowTakesTheNearerCell() {
        XCTAssertEqual(HarmonyScheme.cell(at: 0, width: 240, count: 24), 0)
        XCTAssertEqual(HarmonyScheme.cell(at: 15, width: 240, count: 24), 1)
        XCTAssertEqual(HarmonyScheme.cell(at: 240, width: 240, count: 24), 23, "the right edge: the last")
        XCTAssertEqual(HarmonyScheme.cell(at: -5, width: 240, count: 24), 0)
        XCTAssertNil(HarmonyScheme.cell(at: 10, width: 240, count: 0))
    }

    // MARK: - The keys and the words

    func testAStepOnTheKeysShowsWhatSoundsWhatLeftAndWhereItWent() throws {
        let keys = try XCTUnwrap(HarmonyScheme.keys(from: [60, 64, 69], to: [59, 64, 68]))
        XCTAssertEqual(keys.sounding, [59, 64, 68])
        XCTAssertEqual(keys.left, [60, 69], "E stays under the finger")
        XCTAssertEqual(keys.arcs, [.init(from: 60, to: 59), .init(from: 69, to: 68)])
        XCTAssertEqual(keys.low, 48, "from the C at or below the lowest")
        XCTAssertEqual(keys.high, 71, "to the B at or above the highest")
        let alone = try XCTUnwrap(HarmonyScheme.keys(from: nil, to: [57, 60, 64]))
        XCTAssertEqual(alone.left, [])
        XCTAssertEqual(alone.arcs, [])
        XCTAssertNil(HarmonyScheme.keys(from: nil, to: []))
    }

    func testAMovesStepsGoOneVoicingToTheNext() throws {
        let move = try XCTUnwrap(try harmony(HarmonyMapFixture.bach).stretches[0].moves.first)
        XCTAssertEqual(HarmonyScheme.keys(of: move, step: 0)?.sounding, [60, 62, 69, 74, 77])
        XCTAssertEqual(HarmonyScheme.keys(of: move, step: 2)?.sounding, [60, 64, 67, 72, 76])
        XCTAssertEqual(HarmonyScheme.keys(of: move, step: 9)?.sounding, [60, 64, 67, 72, 76], "past the last: the last step")
    }

    func testAStepIsReadOutInWords() throws {
        let stretch = try harmony(HarmonyMapFixture.elise).stretches[0]
        XCTAssertEqual(HarmonyScheme.said(stretch.steps[0], stretch, russian), "ля минор → ми мажор, 5 раз")
        XCTAssertEqual(HarmonyScheme.said(stretch.steps[2], stretch, russian), "ля минор → до мажор, 1 раз")
        XCTAssertEqual(HarmonyScheme.said(stretch.steps[0], stretch, UIText(language: "en")), "ля минор → ми мажор, 5 times",
                       "the chords' names are music-core's, in the player's language")
    }
}
