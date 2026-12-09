import CoreGraphics
import XCTest

@testable import MotiffLab

/// The harmony scheme's layout (v1.19 lane scheme item 3, plan risk «расстановка должна быть спокойной на любой пьесе»): on
/// music-core's real answers (Für Elise A, B, C; Bach's two parts; Chopin's two descents; Petzold; Tchaikovsky) and a
/// crowded stretch, in the rooms the map gives it (beside the card in landscape, under it upright, on the smallest iPad and
/// a narrow window), no node or bead overlaps another and each stays inside the frame, no arrow runs through a node it does
/// not join and no count is written over one; the zones stand left to right, home, aside, tension; the two main nodes share
/// one line; a step the music takes both ways is drawn as two curves apart. What only the iPad shows (calm to the eye) the
/// walk checks.
final class HarmonySchemeLayoutTests: XCTestCase {
    private let metrics = HarmonySchemeLayout.Metrics(touch: 44, header: 32, margin: 16, gap: 8, bead: 8, glyph: 7)
    /// The scheme's room on a 13-inch iPad in landscape, an 11-inch in landscape and upright, an iPad mini upright, and
    /// smaller ones down to half a screen and a narrow window.
    private let rooms = [CGSize(width: 934, height: 560), CGSize(width: 760, height: 456), CGSize(width: 700, height: 420),
                         CGSize(width: 600, height: 360), CGSize(width: 520, height: 312), CGSize(width: 420, height: 252),
                         CGSize(width: 320, height: 192)]

    private func harmony(_ json: String) throws -> HarmonyMap {
        try XCTUnwrap(try XCTUnwrap(DnaMap(answer: json)).harmonyMap)
    }

    private func stretch(_ json: String, _ index: Int = 0) throws -> HarmonyMap.Stretch {
        try harmony(json).stretches[index]
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    /// No two discs touch and each is inside the frame; no arrow passes through a node it does not join; no count on a node.
    private func assertCalm(_ drawn: HarmonySchemeLayout.Drawn, _ stretch: HarmonyMap.Stretch, _ name: String,
                            file: StaticString = #filePath, line: UInt = #line) {
        let discs = drawn.nodes.map { ($0.id, $0.center, $0.radius) } + drawn.beads.map { ("bead \($0.entry)", $0.center, $0.radius) }
        for (index, a) in discs.enumerated() {
            XCTAssertGreaterThan(a.2, 0, "\(name): \(a.0) is drawn", file: file, line: line)
            XCTAssertTrue(a.1.x - a.2 >= 0 && a.1.x + a.2 <= drawn.size.width && a.1.y - a.2 >= metrics.header
                            && a.1.y + a.2 <= drawn.size.height - metrics.margin,
                          "\(name): \(a.0) inside the frame, under the zones' names", file: file, line: line)
            for b in discs[(index + 1)...] {
                XCTAssertGreaterThanOrEqual(distance(a.1, b.1), a.2 + b.2, "\(name): \(a.0) and \(b.0) apart", file: file, line: line)
            }
        }
        for arrow in drawn.arrows {
            let step = stretch.steps[arrow.step]
            let points = stride(from: 0.1, through: 0.9, by: 0.05).map { arrow.point(CGFloat($0)) }
            for node in drawn.nodes where node.id != step.from && node.id != step.to {
                XCTAssertTrue(points.allSatisfy { distance($0, node.center) >= node.radius },
                              "\(name): \(step.from) → \(step.to) clear of \(node.id)", file: file, line: line)
            }
            if let label = arrow.label {
                XCTAssertTrue(drawn.nodes.allSatisfy { distance(label, $0.center) >= $0.radius + metrics.gap / 2 },
                              "\(name): the count of \(step.from) → \(step.to) on no node", file: file, line: line)
            }
        }
    }

    func testEveryRealSchemeLiesCalmInEveryRoom() throws {
        let pieces: [(String, String)] = [("elise", HarmonyMapFixture.elise), ("bach", HarmonyMapFixture.bach), ("chopin", HarmonyMapFixture.chopin),
                                          ("petzold", HarmonyMapFixture.petzold), ("tchaikovsky", HarmonyMapFixture.tchaikovsky)]
        var drawnCount = 0
        for (name, json) in pieces {
            for stretch in try harmony(json).stretches where stretch.sameAs == nil && !stretch.unclear {
                for room in rooms {
                    let drawn = HarmonySchemeLayout.layout(stretch, in: room, metrics: metrics)
                    assertCalm(drawn, stretch, "\(name) \(stretch.id) \(Int(room.width))×\(Int(room.height))")
                    XCTAssertFalse(drawn.nodes.isEmpty, "\(name) \(stretch.id)")
                }
                drawnCount += 1
            }
        }
        XCTAssertEqual(drawnCount, 12, "Für Elise A, B, C; Bach A · 1, A · 2; Chopin's halves; Petzold A, B; Tchaikovsky A, B, A′")
    }

    func testTheZonesStandHomeAsideTensionAndEachNodeInItsOwn() throws {
        let stretch = try stretch(HarmonyMapFixture.elise, 3) // section C: eight chords
        let drawn = HarmonySchemeLayout.layout(stretch, in: rooms[1], metrics: metrics)
        XCTAssertEqual(drawn.zones.map(\.zone), ["home", "aside", "tension"])
        XCTAssertEqual(drawn.zones.last?.maxX ?? 0, rooms[1].width, accuracy: 0.001)
        XCTAssertEqual(drawn.nodes.count, 8)
        for node in drawn.nodes {
            let zone = try XCTUnwrap(drawn.zones.first { $0.zone == stretch.chord(node.id)?.zone })
            XCTAssertTrue((zone.minX...zone.maxX).contains(node.center.x), "\(node.id) in \(zone.zone)")
        }
    }

    func testTheTwoMainNodesShareOneLine() throws {
        let cases: [(json: String, index: Int)] = [(HarmonyMapFixture.elise, 0), (HarmonyMapFixture.petzold, 1), (HarmonyMapFixture.tchaikovsky, 1)]
        for (json, index) in cases {
            let drawn = HarmonySchemeLayout.layout(try stretch(json, index), in: rooms[2], metrics: metrics)
            let a = try XCTUnwrap(drawn.node("c1"))
            let b = try XCTUnwrap(drawn.node("c2"))
            XCTAssertEqual(a.center.y, b.center.y, accuracy: 0.001)
            XCTAssertLessThan(a.center.x, b.center.x)
        }
    }

    func testWithoutATensionChordTheMostHeardAsideChordStandsOnTheHomesLine() throws {
        // Für Elise's B: Am at home, F, B♭ and C aside, nothing in tension: F, the most heard, on Am's line.
        let drawn = HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.elise, 1), in: rooms[1], metrics: metrics)
        let am = try XCTUnwrap(drawn.node("c1")), f = try XCTUnwrap(drawn.node("c2"))
        XCTAssertEqual(f.center.y, am.center.y, accuracy: 0.001)
        XCTAssertNotEqual(try XCTUnwrap(drawn.node("c3")).center.y, am.center.y)
        XCTAssertNotEqual(try XCTUnwrap(drawn.node("c4")).center.y, am.center.y)
    }

    /// A chord that carries the music from home to tension more often than it goes there straight stands between them.
    func testTheBridgeBetweenHomeAndTensionStandsOnTheirLine() {
        let stretch = built(zones: ["home", "tension", "aside", "aside", "aside"], bars: [6, 5, 3, 2, 1],
                            steps: [(1, 3, 3), (3, 2, 3), (2, 1, 3), (1, 4, 2), (4, 2, 2), (1, 5, 1), (5, 2, 1)])
        let drawn = HarmonySchemeLayout.layout(stretch, in: rooms[0], metrics: metrics)
        let home = drawn.node("c1"), bridge = drawn.node("c3")
        XCTAssertEqual(bridge?.center.y ?? 0, home?.center.y ?? 1, accuracy: 0.001)
        XCTAssertNotEqual(drawn.node("c4")?.center.y, home?.center.y)
        XCTAssertNotEqual(drawn.node("c5")?.center.y, home?.center.y)
    }

    /// Two chords of one row the music goes between most stand side by side (Für Elise's C: A7 → Dm twice).
    func testTheChordsOfARowHeardTogetherStandSideBySide() throws {
        let drawn = HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.elise, 3), in: rooms[1], metrics: metrics)
        let a7 = try XCTUnwrap(drawn.node("c1")), dm = try XCTUnwrap(drawn.node("c2"))
        XCTAssertEqual(a7.center.y, dm.center.y, accuracy: 0.001)
        let between = drawn.nodes.filter { abs($0.center.y - dm.center.y) < 0.001 && $0.center.x > min(a7.center.x, dm.center.x)
            && $0.center.x < max(a7.center.x, dm.center.x) }
        XCTAssertEqual(between.map(\.id), [], "no chord between them")
    }

    /// Bach's «A · 1» (bars 1–19, eight chords) as the proposal's mockup draws it: C, Dm and G on one line, Am → D7 side by
    /// side above, F and C♯dim7 below, Bdim7 over G, the way home G → C under them all.
    func testBachsFirstPartLiesAsTheMockupDrawsIt() throws {
        let stretch = try stretch(HarmonyMapFixture.bach)
        XCTAssertEqual(stretch.label, "A · 1")
        XCTAssertEqual(stretch.chords.map(\.symbol), ["C", "Dm", "G", "Am", "D7", "C♯dim7", "Bdim7", "F"])
        for room in rooms {
            let drawn = HarmonySchemeLayout.layout(stretch, in: room, metrics: metrics)
            func at(_ id: String) -> CGPoint { drawn.node(id)?.center ?? .zero }
            let c = at("c1")
            let dm = at("c2")
            let g = at("c3")
            let am = at("c4")
            let d7 = at("c5")
            let cSharp = at("c6")
            let b = at("c7")
            let f = at("c8")
            XCTAssertTrue(c.y == dm.y && dm.y == g.y && c.x < dm.x && dm.x < g.x, "C → Dm → G on one line, \(room)")
            XCTAssertTrue(am.y == d7.y && am.y < c.y && am.x < d7.x, "Am → D7 above, \(room)")
            XCTAssertTrue(f.y == cSharp.y && f.y > c.y && f.x < cSharp.x, "F and C♯dim7 below, \(room)")
            XCTAssertTrue(b.x == g.x && b.y < g.y, "Bdim7 over G, \(room)")
            let home = try XCTUnwrap(drawn.arrows.first { stretch.steps[$0.step].from == "c3" && stretch.steps[$0.step].to == "c1" })
            XCTAssertGreaterThan(home.point(0.5).y, f.y, "the way home under them all, \(room)")
            XCTAssertNotNil(home.label, "«3 раза», \(room)")
        }
    }

    func testANodeIsSizedByTheBarsItHolds() throws {
        let drawn = HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.elise), in: rooms[0], metrics: metrics)
        let am = try XCTUnwrap(drawn.node("c1")), e = try XCTUnwrap(drawn.node("c2")), c = try XCTUnwrap(drawn.node("c3"))
        XCTAssertGreaterThan(am.radius, e.radius, "Am 7 bars, E 4")
        XCTAssertGreaterThan(e.radius, c.radius, "C 1 bar")
        XCTAssertGreaterThanOrEqual(c.radius * 2, metrics.touch * 0.9, "the lightest still a fingertip where the room allows")
    }

    func testAStepBothWaysIsTwoCurvesApartTheStrongestNamedTheRarePale() throws {
        for room in rooms {
            let drawn = HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.elise), in: room, metrics: metrics)
            let there = try XCTUnwrap(drawn.arrows.first { $0.step == 0 }), back = try XCTUnwrap(drawn.arrows.first { $0.step == 1 })
            let middle = (there.start.y + there.end.y) / 2
            XCTAssertTrue((there.point(0.5).y - middle) * (back.point(0.5).y - middle) < 0, "one above the line, one below, \(room)")
            XCTAssertNotNil(there.label, "«4 раза», \(room)")
            XCTAssertNotNil(back.label, "«2 раза», \(room)")
            XCTAssertGreaterThan(there.width, back.width, "width by how often")
            XCTAssertFalse(there.pale || back.pale)
        }
        // Tchaikovsky's A: Gm → F♯dim and back once each: pale, unsaid.
        let once = HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.tchaikovsky), in: rooms[0], metrics: metrics)
        XCTAssertEqual(once.arrows.map(\.step), [0, 1])
        XCTAssertTrue(once.arrows.allSatisfy { $0.pale && $0.label == nil }, "heard once: pale, «1 раз» left unsaid")
    }

    func testADescentRunsFromHomeToWhereItArrivesInTension() throws {
        let stretch = try stretch(HarmonyMapFixture.chopin)
        let drawn = HarmonySchemeLayout.layout(stretch, in: rooms[0], metrics: metrics)
        XCTAssertEqual(drawn.beads.map(\.entry), Array(1...8), "the first, on Em, and the last, on B7, are their nodes")
        let home = try XCTUnwrap(drawn.node("c1")), tension = try XCTUnwrap(drawn.node("c7"))
        XCTAssertLessThan(home.center.x, drawn.zones[1].minX)
        XCTAssertGreaterThan(tension.center.x, drawn.zones[1].maxX)
        XCTAssertLessThan(home.center.y, tension.center.y, "the bass starts high and ends low")
        let ys = drawn.beads.map(\.center.y)
        XCTAssertEqual(ys, ys.sorted(), "lower notes lower down")
        XCTAssertEqual(drawn.beads.filter(\.named).map { stretch.beads[$0.entry].symbol }, ["E7", "Am7/E", "F♯m7♭5/E", "D7", "Dm7"].map(Optional.init),
                       "named only where music-core is sure, while there is room")
        var larger = metrics
        larger.glyph = 2 * metrics.glyph // the reader's text size made larger
        let named = HarmonySchemeLayout.layout(stretch, in: rooms[0], metrics: larger).beads.filter(\.named).count
        XCTAssertLessThan(named, drawn.beads.filter(\.named).count, "a larger text: fewer names, each with its room")
        XCTAssertEqual(drawn.arrows.map(\.step), [], "no way home in the steps: none drawn")
        XCTAssertEqual(drawn.line.count, drawn.beads.count + 2)
    }

    /// Chopin's second half opens on B7 before Em, arrives on Bsus4 and goes home: the upbeat and the arrival home are no
    /// beads, the tension node is Bsus4 where the descent arrives, and the way home bends under the beads.
    func testADescentsUpbeatAndArrivalHomeAreNoBeads() throws {
        let stretch = try stretch(HarmonyMapFixture.chopin, 1)
        for room in rooms {
            let drawn = HarmonySchemeLayout.layout(stretch, in: room, metrics: metrics)
            XCTAssertEqual(drawn.beads.map(\.entry), Array(2...10), "\(room)")
            XCTAssertEqual(drawn.nodes.map(\.id), ["c2", "c4"], "Em at home, Bsus4 in tension, not B7")
            let home = try XCTUnwrap(drawn.arrows.first)
            XCTAssertEqual(drawn.arrows.map(\.step), [4], "Bsus4 → Em")
            let beadsMiddle = drawn.beads.map(\.center.y).reduce(0, +) / CGFloat(drawn.beads.count)
            XCTAssertGreaterThan(home.point(0.5).y, beadsMiddle, "the way home under the beads, \(room)")
            XCTAssertEqual(drawn.line.count, drawn.beads.count + 2)
        }
    }

    func testACrowdedStretchStillLiesCalm() {
        let zones: [String] = ["home", "home", "tension", "tension", "aside", "aside", "aside", "aside", "aside", "aside", "aside", "aside"]
        let bars: [Int] = [12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1]
        // Each chord to the next, heard 1 to 4 times in turn, and tension home six times.
        let steps: [(Int, Int, Int)] = [(1, 2, 1), (2, 3, 2), (3, 4, 3), (4, 5, 4), (5, 6, 1), (6, 7, 2), (7, 8, 3), (8, 9, 4),
                                        (9, 10, 1), (10, 11, 2), (11, 12, 3), (3, 1, 6)]
        let crowded = built(zones: zones, bars: bars, steps: steps)
        for room in rooms {
            let drawn = HarmonySchemeLayout.layout(crowded, in: room, metrics: metrics)
            XCTAssertEqual(drawn.nodes.count, 12)
            let discs = drawn.nodes.map { ($0.center, $0.radius) }
            for (index, a) in discs.enumerated() {
                XCTAssertTrue(a.0.x - a.1 >= 0 && a.0.x + a.1 <= room.width && a.0.y - a.1 >= 0 && a.0.y + a.1 <= room.height)
                for b in discs[(index + 1)...] { XCTAssertGreaterThanOrEqual(distance(a.0, b.0), a.1 + b.1, "crowded \(Int(room.width))") }
            }
            XCTAssertLessThanOrEqual(drawn.arrows.compactMap(\.label).count, 4, "at most four counts said")
        }
    }

    /// While the stretch plays the map is drawn about 30 times a second: the layout is worked out once per stretch and
    /// room, again for another stretch, another room or another text size.
    func testTheLayoutIsWorkedOutOncePerStretchAndRoom() throws {
        let cache = HarmonySchemeLayout.Cache()
        let a = try stretch(HarmonyMapFixture.elise), c = try stretch(HarmonyMapFixture.elise, 3)
        let first = cache.layout(a, in: rooms[0], metrics: metrics)
        for _ in 0..<30 { XCTAssertEqual(cache.layout(a, in: rooms[0], metrics: metrics), first) }
        XCTAssertEqual(cache.made, 1, "a second of playing: one layout")
        XCTAssertEqual(first, HarmonySchemeLayout.layout(a, in: rooms[0], metrics: metrics), "the layout itself")
        _ = cache.layout(a, in: rooms[1], metrics: metrics)
        _ = cache.layout(c, in: rooms[1], metrics: metrics)
        var larger = metrics
        larger.glyph = 2 * metrics.glyph
        _ = cache.layout(c, in: rooms[1], metrics: larger)
        XCTAssertEqual(cache.made, 4, "another room, another stretch, another text size")
    }

    /// A stretch read unsure keeps its clear chords (E-hmap-7), and still no scheme is drawn of them (E-scheme-4).
    func testAnUnclearStretchOrNoRoomDrawsNothing() throws {
        let unclear = try stretch(HarmonyMapFixture.bach).readUnsure()
        XCTAssertFalse(unclear.chords.isEmpty)
        XCTAssertTrue(HarmonySchemeLayout.layout(unclear, in: rooms[0], metrics: metrics).nodes.isEmpty)
        XCTAssertTrue(HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.elise), in: .zero, metrics: metrics).nodes.isEmpty)
    }

    func testATouchLandsOnANodeAStepABeadOrNothing() throws {
        let drawn = HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.elise), in: rooms[0], metrics: metrics)
        let am = try XCTUnwrap(drawn.node("c1"))
        XCTAssertEqual(HarmonySchemeLayout.hit(am.center, in: drawn, metrics: metrics), .node("c1"))
        XCTAssertEqual(HarmonySchemeLayout.hit(CGPoint(x: am.center.x + am.radius - 1, y: am.center.y), in: drawn, metrics: metrics), .node("c1"))
        let there = try XCTUnwrap(drawn.arrows.first { $0.step == 0 })
        XCTAssertEqual(HarmonySchemeLayout.hit(there.point(0.5), in: drawn, metrics: metrics), .step(0))
        XCTAssertNil(HarmonySchemeLayout.hit(CGPoint(x: 2, y: rooms[0].height - 2), in: drawn, metrics: metrics), "E-scheme-3")
        let descent = HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.chopin), in: rooms[0], metrics: metrics)
        let bead = try XCTUnwrap(descent.beads.first)
        XCTAssertEqual(HarmonySchemeLayout.hit(bead.center, in: descent, metrics: metrics), .bead(bead.entry))
    }

    /// A stretch built here: chords c1… in the zones given, weighted by `bars`, and steps (from, to, count) by their numbers.
    private func built(zones: [String], bars: [Int], steps: [(Int, Int, Int)]) -> HarmonyMap.Stretch {
        let chords = zones.indices.map { index in
            HarmonyMap.Chord(id: "c\(index + 1)", symbol: "X\(index)", variants: [], voicings: [], name: "", degree: "", function: "none",
                             zone: zones[index], pull: index == 6 ? "G" : nil, bars: bars[index],
                             first: .init(onset: 0, end: 720, firstBar: 1, lastBar: 1), voicing: [60],
                             card: .init(step: 0, alter: 0, type: "major", role: nil))
        }
        return HarmonyMap.Stretch(id: "h1", section: "s", label: "A", sameAs: nil, passage: .init(onset: 0, end: 7200, firstBar: 1, lastBar: 10),
                                  lead: "", kind: "web", key: "", chords: chords,
                                  steps: steps.map { HarmonyMap.Step(from: "c\($0.0)", to: "c\($0.1)", count: $0.2, move: nil) },
                                  moves: [], order: [], descent: nil)
    }
}
