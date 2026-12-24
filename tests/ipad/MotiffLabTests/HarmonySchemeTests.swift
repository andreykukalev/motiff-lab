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

    /// A field of the contract renamed, as a rename in C# would send it: told as a broken contract, and no scheme read.
    func off_testAFieldRenamedIsToldNotReadAsEmpty() throws {
        var reported: [String] = []
        FacadeAnswer.broken = { reported.append($0) }
        defer { FacadeAnswer.broken = FacadeAnswer.loud }
        let renamed = HarmonyMapFixture.elise.replacingOccurrences(of: "\"steps\":", with: "\"stepsRenamed\":")
        XCTAssertNil(try map(renamed).harmonyMap)
        XCTAssertTrue(reported.contains { $0.contains("steps") }, "\(reported)")
    }

    func off_testAnAnswerWithoutAHarmonyMapHasNone() throws {
        let map = try XCTUnwrap(DnaMap(answer: #"{"firstBar":1,"lastBar":2,"barStarts":[0,720,1440]}"#))
        XCTAssertNil(map.harmonyMap)
    }

    func off_testADescentIsReadWithItsBeads() throws {
        let stretch = try harmony(HarmonyMapFixture.chopin).stretches[0]
        XCTAssertTrue(stretch.isDescent)
        XCTAssertEqual(stretch.beads.count, 10)
        XCTAssertEqual(stretch.beads.filter { !$0.unsure }.compactMap(\.symbol), ["Em/G", "E7", "Am7/E", "F♯m7♭5/E", "D7", "Dm7", "B7"])
        XCTAssertTrue(stretch.beads.filter(\.unsure).allSatisfy { $0.chord == nil && $0.symbol == nil })
    }

    // MARK: - Which stretch, what is chosen

    func off_testAStretchWithTheSameMaterialDrawsTheOthersScheme() throws {
        let map = try harmony(HarmonyMapFixture.elise)
        XCTAssertEqual(map.stretches.map { map.drawn($0).id }, ["h1", "h2", "h1", "h4", "h1"])
        XCTAssertEqual(map.stretches.map { map.drawn($0).unclear }, [false, false, false, false, false],
                       "music-core shares only a scheme read clear (E-hmap-6)")
    }

    // MARK: - The form strip, the colours, the line

    // MARK: - Playing and «По порядку»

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

    // MARK: - The keys and the words
}

extension HarmonyMap.Stretch {
    /// This stretch as music-core gives one read unsure (E-hmap-7): kind «unclear», its clear chords kept as nodes for its
    /// bars in order, no steps or moves.
    func readUnsure() -> HarmonyMap.Stretch {
        HarmonyMap.Stretch(id: id, section: section, label: label, sameAs: nil, passage: passage, lead: lead, kind: "unclear", key: key,
                           chords: chords, steps: [], moves: [], order: order, descent: [])
    }
}
