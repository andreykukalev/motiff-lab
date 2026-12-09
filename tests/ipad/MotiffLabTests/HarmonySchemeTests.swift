import XCTest

@testable import MotiffLab

/// The harmony scheme's reading and rules (v1.19 «Схема гармонии», lane scheme items 1 and 2): music-core's `harmonyMap`
/// read whole from the `dna` answer, and the screen's rules over it (which stretch shows, what is chosen first, the form
/// strip, what lights as the stretch plays, «По порядку», the keys of a move's step and of a chord's forms, the words read
/// out). On music-core's real answers (`HarmonyMapFixture`: Für Elise's golden, the starter pieces).
final class HarmonySchemeTests: XCTestCase {
    private let russian = UIText(language: "ru")

    /// A piece's map as the `dna` answer gives it: its bars, form and harmony map.
    private func map(_ json: String) throws -> DnaMap {
        try XCTUnwrap(DnaMap(answer: json))
    }

    private func harmony(_ json: String) throws -> HarmonyMap {
        try XCTUnwrap(try map(json).harmonyMap)
    }

    // MARK: - Reading

    func testTheDnaAnswerIsReadWithItsHarmonyMapWhole() throws {
        let read = try harmony(HarmonyMapFixture.elise)
        XCTAssertEqual(read.status, "ready")
        XCTAssertEqual(read.stretches.map(\.id), ["h1", "h2", "h3", "h4", "h5"])
        XCTAssertEqual(read.stretches.map(\.label), ["A", "B", "A", "C", "A"])
        let a = read.stretches[0]
        XCTAssertEqual(a.section, "section_1")
        XCTAssertEqual(a.chords.map(\.symbol), ["Am", "E", "C"])
        XCTAssertEqual(a.chords.map(\.zone), ["home", "tension", "aside"])
        XCTAssertEqual(a.steps.first, HarmonyMap.Step(from: "c1", to: "c2", count: 4, move: "m1"))
        XCTAssertEqual(a.moves.first?.where, "Так 6 раз в разделе A и ещё в C.")
        XCTAssertEqual(a.moves.first?.hand, [[60, 64, 69], [59, 64, 68], [60, 64, 69]])
        XCTAssertFalse(a.moves.first?.mei.isEmpty ?? true)
        XCTAssertEqual(a.order.count, 24)
        XCTAssertTrue(a.beads.isEmpty, "a web has no beads")
        XCTAssertEqual(a.range, 0..<16_560)
        XCTAssertEqual(read.stretches[2].sameAs, "h1")
        XCTAssertTrue(read.stretches[2].chords.isEmpty, "a stretch with the same material has no nodes of its own")
        let f = try XCTUnwrap(read.stretches[1].chord("c2"))
        XCTAssertEqual(f.variants, ["F", "Fmaj7/C", "Fmaj7"])
        XCTAssertEqual(f.voicings.count, f.variants.count, "one voicing per form")
        XCTAssertEqual(read.stretches[3].chord("c1")?.pull, "Dm", "A7 pulls to Dm")
        // Each chord as the app's one chord card takes it (`ChordGlance`, E-scheme-17).
        let am = try XCTUnwrap(a.chord("c1"))
        XCTAssertEqual(am.card.request, ChordCardRequest(step: 5, alter: 0, type: "minor", role: "i · тоника"))
        let bFlat = try XCTUnwrap(read.stretches[3].chords.first { $0.symbol == "B♭" })
        XCTAssertEqual(bFlat.card.request, ChordCardRequest(step: 6, alter: -1, type: "major", role: "♭II"), "B♭, spelled as its symbol")
    }

    /// A piece with no form: one stretch with no section and no letter (E-hmap-9), read, and its words without a letter.
    func testAStretchWithoutASectionIsReadAndSaidWithoutALetter() throws {
        let formless = HarmonyMapFixture.petzold.replacingOccurrences(of: #""section":"section_1","label":"A""#, with: #""section":null,"label":"""#)
        let stretch = try XCTUnwrap(try harmony(formless).stretches.first)
        XCTAssertNil(stretch.section)
        XCTAssertEqual(HarmonyScheme.words(stretch, russian, lettered: "scheme.moveOf", piece: "scheme.moveOfPiece"), "Ход")
        XCTAssertEqual(HarmonyScheme.words(stretch, russian, lettered: "scheme.chordBars", piece: "scheme.chordBarsPiece", "8 тактов"), "Звучит 8 тактов в пьесе")
        let lettered = try XCTUnwrap(try harmony(HarmonyMapFixture.petzold).stretches.first)
        XCTAssertEqual(HarmonyScheme.words(lettered, russian, lettered: "scheme.moveOf", piece: "scheme.moveOfPiece"), "Ход · раздел A")
        XCTAssertEqual(HarmonyScheme.words(lettered, russian, lettered: "scheme.chordBars", piece: "scheme.chordBarsPiece", "8 тактов"), "Звучит 8 тактов в разделе A")
    }

    /// A field of the contract renamed, as a rename in C# would send it: told as a broken contract, and no scheme read.
    func testAFieldRenamedIsToldNotReadAsEmpty() throws {
        var reported: [String] = []
        FacadeAnswer.broken = { reported.append($0) }
        defer { FacadeAnswer.broken = FacadeAnswer.loud }
        let renamed = HarmonyMapFixture.elise.replacingOccurrences(of: "\"steps\":", with: "\"stepsRenamed\":")
        XCTAssertNil(try map(renamed).harmonyMap)
        XCTAssertTrue(reported.contains { $0.contains("steps") }, "\(reported)")
    }

    func testAnAnswerWithoutAHarmonyMapHasNone() throws {
        let map = try XCTUnwrap(DnaMap(answer: #"{"firstBar":1,"lastBar":2,"barStarts":[0,720,1440]}"#))
        XCTAssertNil(map.harmonyMap)
    }

    func testADescentIsReadWithItsBeads() throws {
        let stretch = try harmony(HarmonyMapFixture.chopin).stretches[0]
        XCTAssertTrue(stretch.isDescent)
        XCTAssertEqual(stretch.beads.count, 10)
        XCTAssertEqual(stretch.beads.filter { !$0.unsure }.compactMap(\.symbol), ["Em/G", "E7", "Am7/E", "F♯m7♭5/E", "D7", "Dm7", "B7"])
        XCTAssertTrue(stretch.beads.filter(\.unsure).allSatisfy { $0.chord == nil && $0.symbol == nil })
    }

    // MARK: - Which stretch, what is chosen

    func testTheStretchShownIsTheChosenOneElseTheFirstWithAScheme() throws {
        let map = try harmony(HarmonyMapFixture.elise)
        XCTAssertEqual(HarmonyScheme.stretch(map, chosen: nil)?.id, "h1")
        XCTAssertEqual(HarmonyScheme.stretch(map, chosen: "h4")?.id, "h4")
        XCTAssertEqual(HarmonyScheme.stretch(map, chosen: "gone")?.id, "h1")
        let unsure = try harmony(HarmonyMapFixture.bach).stretches[0].readUnsure()
        XCTAssertEqual(HarmonyScheme.stretch(HarmonyMap(status: "partial", stretches: [unsure]), chosen: nil)?.id, "h1",
                       "an unclear stretch shows where it is the only one")
        let unclearFirst = HarmonyMap(status: "partial", stretches: [unsure, map.stretches[1]])
        XCTAssertEqual(HarmonyScheme.stretch(unclearFirst, chosen: nil)?.id, "h2", "the first with a scheme")
        XCTAssertNil(HarmonyScheme.stretch(HarmonyMap(status: "notYet", stretches: map.stretches), chosen: nil), "E-scheme-1")
        XCTAssertNil(HarmonyScheme.stretch(nil, chosen: nil))
    }

    func testAStretchWithTheSameMaterialDrawsTheOthersScheme() throws {
        let map = try harmony(HarmonyMapFixture.elise)
        XCTAssertEqual(map.stretches.map { map.drawn($0).id }, ["h1", "h2", "h1", "h4", "h1"])
        XCTAssertEqual(map.stretches.map { map.drawn($0).unclear }, [false, false, false, false, false],
                       "music-core shares only a scheme read clear (E-hmap-6)")
    }

    func testTheCardShowsTheFirstMoveElseTheHeaviestChord() throws {
        let elise = try harmony(HarmonyMapFixture.elise).stretches[0]
        XCTAssertEqual(HarmonyScheme.choice(nil, in: elise), .move("m1"))
        XCTAssertEqual(HarmonyScheme.choice(.chord("c3"), in: elise), .chord("c3"), "the player's choice stays")
        let chopin = try harmony(HarmonyMapFixture.chopin).stretches[0]
        XCTAssertEqual(HarmonyScheme.choice(nil, in: chopin), .chord("c7"), "E-scheme-2: no move, the heaviest chord, B7")
    }

    // MARK: - The form strip, the colours, the line

    func testTheStripHasEverySectionWithItsStretches() throws {
        let map = try map(HarmonyMapFixture.elise)
        let strip = HarmonyScheme.strip(map.form, try XCTUnwrap(map.harmonyMap))
        XCTAssertEqual(strip.map(\.section.label), ["A", "B", "A", "C", "A"])
        XCTAssertEqual(strip.map { $0.parts.map(\.id) }, [["h1"], ["h2"], ["h3"], ["h4"], ["h5"]])
        XCTAssertEqual(strip.map(\.bars), [24, 16, 22, 23, 22])
        let whole: [[Double]] = [[1], [1], [1], [1], [1]]
        XCTAssertEqual(strip.map(\.shares), whole)
        let none = HarmonyScheme.strip(map.form, HarmonyMap(status: "partial", stretches: []))
        XCTAssertEqual(none.map(\.parts.count), [0, 0, 0, 0, 0], "a section without a scheme stays in the strip")
    }

    /// A section split at its closes home (E-hmap-8; Bach's prelude after the close of bar 19): «A · 1», «A · 2» under one
    /// letter, each as wide as its bars.
    func testASplitSectionsPartsTakeItsWidthByTheirBars() throws {
        let map = try map(HarmonyMapFixture.bach)
        let strip = HarmonyScheme.strip(map.form, try XCTUnwrap(map.harmonyMap))
        XCTAssertEqual(strip.map(\.section.label), ["A"])
        let section = try XCTUnwrap(strip.first)
        XCTAssertEqual(section.bars, 35)
        XCTAssertEqual(section.parts.map(\.label), ["A · 1", "A · 2"])
        XCTAssertEqual(section.parts.map(\.bars), [19, 16])
        XCTAssertEqual(section.shares[0], 19.0 / 35, accuracy: 1e-9)
        XCTAssertEqual(section.shares[1], 16.0 / 35, accuracy: 1e-9)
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
        let memo = HarmonyScheme.memo(stretch, map, russian)
        XCTAssertEqual(memo.heading, "ля минор · 3/8 · ♩ = 72", "the stretch's key in place of the piece's")
        XCTAssertEqual(HarmonyScheme.headingSaid(memo, russian), "Тональность: ля минор. Размер и темп: 3/8 · ♩ = 72")
        // The memo's own heading: «→» where the metre changes; the piece's key where the stretch names none.
        map.meter.append(.init(signature: "2/4", firstBar: 49, lastBar: 60))
        let keyless = HarmonyMap.Stretch(id: "h9", section: nil, label: "", sameAs: nil, passage: stretch.passage, lead: "", kind: "web",
                                         key: "", chords: [], steps: [], moves: [], order: [], descent: [])
        XCTAssertEqual(HarmonyScheme.memo(keyless, map, russian).heading, "A minor · 3/8 → 2/4 · ♩ = 72")
    }

    // MARK: - Playing and «По порядку»

    func testTheBarSoundingAndTheStepIntoItAreLit() throws {
        let map = try map(HarmonyMapFixture.elise)
        let stretch = try XCTUnwrap(map.harmonyMap).stretches[0]
        // Bar 3 (E) after bar 2 (Am): the step Am → E.
        let lit = try XCTUnwrap(HarmonyScheme.lit(stretch, drawn: stretch, map, tick: 1680 + 10))
        XCTAssertEqual(lit.cell, 3)
        XCTAssertEqual(lit.chord, "c2")
        XCTAssertEqual(lit.step, 0)
        XCTAssertNil(lit.bead, "a web has no beads")
        // Bar 8, read unsure: its cell lights, no chord, no step.
        let unsure = try XCTUnwrap(HarmonyScheme.lit(stretch, drawn: stretch, map, tick: 5280))
        XCTAssertEqual(unsure.cell, 8)
        XCTAssertNil(unsure.chord)
        XCTAssertNil(unsure.step)
        XCTAssertNil(HarmonyScheme.lit(stretch, drawn: stretch, map, tick: 20_000), "outside the stretch")
        // The A that comes back shows the first A's scheme and lights it: bar 42 (E) after bar 41 (Am).
        let back = try XCTUnwrap(map.harmonyMap).stretches[2]
        let again = try XCTUnwrap(HarmonyScheme.lit(back, drawn: stretch, map, tick: try XCTUnwrap(map.bar(42)).lowerBound))
        XCTAssertEqual(again.chord, "c2")
        XCTAssertEqual(again.step, 0)
    }

    func testTheStepIntoABarComesFromTheLastChordThatDiffers() throws {
        let map = try harmony(HarmonyMapFixture.elise)
        let order = map.stretches[0].order
        XCTAssertNil(HarmonyScheme.step(into: 0, order), "a bar with no chord")
        XCTAssertNil(HarmonyScheme.step(into: 2, order), "the first chord: nothing before it")
        XCTAssertEqual(HarmonyScheme.step(into: 3, order)?.from, "c1")
        XCTAssertEqual(HarmonyScheme.step(into: 6, order)?.from, "c2", "over a bar without a chord")
        XCTAssertNil(HarmonyScheme.step(into: 99, order))
        // Section C, bars 78–80: E, then Am held over two bars: still the step E → Am into the second.
        let c = map.stretches[3].order
        XCTAssertEqual(c[19].bar, 80)
        XCTAssertEqual(HarmonyScheme.step(into: 19, c)?.from, "c8")
        XCTAssertEqual(HarmonyScheme.step(into: 19, c)?.to, "c3")
    }

    func testAChoicePointsAtItsCells() throws {
        let map = try map(HarmonyMapFixture.elise)
        let stretch = try XCTUnwrap(map.harmonyMap).stretches[0]
        XCTAssertEqual(HarmonyScheme.cells(.move("m1"), stretch, drawn: stretch, map), [2, 3, 4, 5, 6], "the move's first place, bars 2–6")
        XCTAssertEqual(HarmonyScheme.cells(.chord("c3"), stretch, drawn: stretch, map), [10])
        XCTAssertEqual(HarmonyScheme.cells(nil, stretch, drawn: stretch, map), [])
        let chopin = try self.map(HarmonyMapFixture.chopin)
        let first = try XCTUnwrap(chopin.harmonyMap).stretches[0]
        XCTAssertEqual(HarmonyScheme.cells(.bead(3), first, drawn: first, chopin), [4], "E7 is struck in bar 4")
    }

    // MARK: - A descent shown for a stretch with the same material

    /// Chopin's first half as if it came back twelve bars later with the same material (`sameAs`), its own beads struck
    /// there.
    private func returned(_ first: HarmonyMap.Stretch, by ticks: Double, bars: Int) -> HarmonyMap.Stretch {
        let passage = DnaMap.Passage(onset: first.passage.onset + ticks, end: first.passage.end + ticks,
                                     firstBar: first.passage.firstBar + bars, lastBar: first.passage.lastBar + bars)
        return HarmonyMap.Stretch(id: "h9", section: first.section, label: first.label, sameAs: first.id, passage: passage, lead: "",
                                  kind: first.kind, key: first.key, chords: [], steps: [], moves: [],
                                  order: first.order.map { HarmonyMap.Bar(bar: $0.bar + bars, chord: $0.chord, unsure: $0.unsure, close: $0.close) },
                                  descent: first.beads.map { HarmonyMap.Bead(chord: $0.chord, symbol: $0.symbol, low: $0.low, at: $0.at + ticks, unsure: $0.unsure) })
    }

    func testAStretchShowingAnothersDescentLightsAndPointsAtItsBeads() throws {
        let chopin = try map(HarmonyMapFixture.chopin)
        let first = try XCTUnwrap(chopin.harmonyMap).stretches[0]
        let again = returned(first, by: 23_040, bars: 12)
        // While the return plays, its E7 (its own fourth bead) lights the drawn E7.
        let lit = try XCTUnwrap(HarmonyScheme.lit(again, drawn: first, chopin, tick: again.beads[3].at + 10))
        XCTAssertEqual(lit.bead, 3)
        XCTAssertEqual(lit.chord, "c2")
        // The drawn E7 chosen points at the return's own bar.
        XCTAssertEqual(HarmonyScheme.cells(.bead(3), again, drawn: first, chopin), [4])
        XCTAssertEqual(again.order[4].bar, 16)
    }

    func testABeadIsMatchedByItsChordAtTheNearestPointOfTheWay() throws {
        let beads = try harmony(HarmonyMapFixture.chopin).stretches[0].beads
        let itself: [Int?] = beads.indices.map { Optional($0) }
        let matched: [Int?] = beads.indices.map { HarmonyScheme.matched($0, from: beads, to: beads) }
        XCTAssertEqual(matched, itself, "one descent: itself")
        let later = Array(beads.dropFirst(2)) // two chords fewer at the start
        XCTAssertEqual(HarmonyScheme.matched(1, from: later, to: beads), 3, "E7 to E7")
        XCTAssertEqual(HarmonyScheme.matched(7, from: later, to: beads), 9, "B7 to B7")
        XCTAssertNil(HarmonyScheme.matched(0, from: beads, to: later), "no Em/G there")
        XCTAssertNil(HarmonyScheme.matched(99, from: beads, to: beads))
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
        let move = try XCTUnwrap(try harmony(HarmonyMapFixture.elise).stretches[0].moves.first)
        XCTAssertEqual(HarmonyScheme.keys(of: move, step: 0)?.sounding, [59, 64, 68], "Am → E")
        XCTAssertEqual(HarmonyScheme.keys(of: move, step: 0)?.left, [60, 69])
        XCTAssertEqual(HarmonyScheme.keys(of: move, step: 1)?.sounding, [60, 64, 69], "E → Am")
        XCTAssertEqual(HarmonyScheme.keys(of: move, step: 9)?.sounding, [60, 64, 69], "past the last: the last step")
        XCTAssertEqual(HarmonyScheme.keys(of: move, step: 0)?.written, false, "the app's voicings: plum")
    }

    /// E-scheme-16: a hand taken from the left hand's block chords as written is drawn so (ink, «как в нотах»).
    func testAHandAsWrittenIsShownAsWritten() throws {
        let composed = try XCTUnwrap(try harmony(HarmonyMapFixture.elise).stretches[0].moves.first)
        let written = HarmonyMap.Move(id: composed.id, name: composed.name, kind: composed.kind, chords: composed.chords, terms: composed.terms,
                                      hand: [[48, 52, 55], [47, 50, 55], [48, 52, 55]], handWritten: true, handWords: composed.handWords,
                                      where: composed.where, passages: composed.passages, mei: composed.mei)
        let keys = try XCTUnwrap(HarmonyScheme.keys(of: written, step: 0))
        XCTAssertTrue(keys.written)
        XCTAssertEqual(keys.sounding, [47, 50, 55])
        XCTAssertEqual(keys.left, [48, 52])
        XCTAssertEqual(HarmonyScheme.keys(from: nil, to: [57, 60, 64])?.written, false, "a chord's forms are the app's")
    }

    /// A chord's forms one by one on the keys (plan item 5), each as music-core voices it (`voicings`).
    func testAChordsFormsGoOneByOneEachWithItsVoicing() throws {
        let f = try XCTUnwrap(try harmony(HarmonyMapFixture.elise).stretches[1].chord("c2"))
        XCTAssertEqual(HarmonyScheme.form(f, 0).symbol, "F")
        XCTAssertEqual(HarmonyScheme.form(f, 0).voicing, [65, 69, 72])
        XCTAssertEqual(HarmonyScheme.form(f, 1).symbol, "Fmaj7/C")
        XCTAssertEqual(HarmonyScheme.form(f, 1).voicing, [72, 76, 77, 81])
        XCTAssertEqual(HarmonyScheme.form(f, 9).index, 2, "past the last: the last")
        XCTAssertEqual(HarmonyScheme.form(f, -1).index, 0)
        let bare = HarmonyMap.Chord(id: "c1", symbol: "Am", variants: [], voicings: [], name: "", degree: "", function: "tonic",
                                    zone: "home", pull: nil, bars: 1, first: f.first, voicing: [57, 60, 64], card: f.card)
        XCTAssertEqual(HarmonyScheme.form(bare, 3).symbol, "Am", "no forms: the chord itself")
        XCTAssertEqual(HarmonyScheme.form(bare, 3).voicing, [57, 60, 64])
    }

    func testAStepIsReadOutInWords() throws {
        let stretch = try harmony(HarmonyMapFixture.elise).stretches[0]
        XCTAssertEqual(HarmonyScheme.said(stretch.steps[0], stretch, russian), "ля минор → ми мажор, 4 раза")
        XCTAssertEqual(HarmonyScheme.said(stretch.steps[1], stretch, russian), "ми мажор → ля минор, 2 раза")
        XCTAssertEqual(HarmonyScheme.said(stretch.steps[0], stretch, UIText(language: "en")), "ля минор → ми мажор, 4 times",
                       "the chords' names are music-core's, in the piece's language")
    }
}

extension HarmonyMap.Stretch {
    /// This stretch as music-core gives one read unsure (E-hmap-7): kind «unclear», its clear chords kept as nodes for its
    /// bars in order, no steps or moves.
    func readUnsure() -> HarmonyMap.Stretch {
        HarmonyMap.Stretch(id: id, section: section, label: label, sameAs: nil, passage: passage, lead: lead, kind: "unclear", key: key,
                           chords: chords, steps: [], moves: [], order: order, descent: [])
    }
}
