import CoreGraphics
import XCTest

@testable import MotiffLab

/// The harmony scheme's layout (v1.19 lane scheme item 3, plan risk «расстановка должна быть спокойной на любой пьесе»): on
/// the mockups' stretches (Für Elise A, Bach, Chopin) and a crowded one, in a landscape and an upright room and a small one,
/// no node or bead overlaps another and each stays inside the frame; the zones stand left to right, home, aside, tension;
/// the two main nodes share one line; a step the music takes both ways is drawn as two curves apart. What only the iPad
/// shows (calm to the eye on the starter pieces) the walk checks.
final class HarmonySchemeLayoutTests: XCTestCase {
    private let metrics = HarmonySchemeLayout.Metrics(touch: 44, header: 32, margin: 16, gap: 8, bead: 8)
    /// The scheme's room beside the card in landscape, under it upright, and on the smallest iPad upright.
    private let rooms = [CGSize(width: 900, height: 540), CGSize(width: 700, height: 420), CGSize(width: 420, height: 252)]

    private func stretch(_ json: String) throws -> HarmonyMap.Stretch {
        try XCTUnwrap(try JSONDecoder().decode(HarmonyMap.self, from: Data(json.utf8)).stretches.first)
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    /// No two discs touch and each is inside the frame.
    private func assertCalm(_ drawn: HarmonySchemeLayout.Drawn, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let discs = drawn.nodes.map { ($0.id, $0.center, $0.radius) } + drawn.beads.map { ("bead \($0.entry)", $0.center, $0.radius) }
        for (index, a) in discs.enumerated() {
            XCTAssertGreaterThan(a.2, 0, "\(name): \(a.0) is drawn", file: file, line: line)
            XCTAssertTrue(a.1.x - a.2 >= 0 && a.1.x + a.2 <= drawn.size.width && a.1.y - a.2 >= 0 && a.1.y + a.2 <= drawn.size.height,
                          "\(name): \(a.0) inside the frame", file: file, line: line)
            for b in discs[(index + 1)...] {
                XCTAssertGreaterThanOrEqual(distance(a.1, b.1), a.2 + b.2, "\(name): \(a.0) and \(b.0) apart", file: file, line: line)
            }
        }
    }

    func testTheMockupsStretchesLieCalmInEveryRoom() throws {
        for (name, json) in [("elise", HarmonyMapFixture.elise), ("bach", HarmonyMapFixture.bach), ("chopin", HarmonyMapFixture.chopin)] {
            let stretch = try stretch(json)
            for room in rooms {
                let drawn = HarmonySchemeLayout.layout(stretch, in: room, metrics: metrics)
                assertCalm(drawn, "\(name) \(Int(room.width))×\(Int(room.height))")
                XCTAssertFalse(drawn.nodes.isEmpty, name)
            }
        }
    }

    func testTheZonesStandHomeAsideTensionAndEachNodeInItsOwn() throws {
        let stretch = try stretch(HarmonyMapFixture.bach)
        let drawn = HarmonySchemeLayout.layout(stretch, in: rooms[0], metrics: metrics)
        XCTAssertEqual(drawn.zones.map(\.zone), ["home", "aside", "tension"])
        XCTAssertEqual(drawn.zones.last?.maxX ?? 0, rooms[0].width, accuracy: 0.001)
        for node in drawn.nodes {
            let zone = try XCTUnwrap(drawn.zones.first { $0.zone == stretch.chord(node.id)?.zone })
            XCTAssertTrue((zone.minX...zone.maxX).contains(node.center.x), "\(node.id) in \(zone.zone)")
        }
    }

    func testTheTwoMainNodesShareOneLine() throws {
        for json in [HarmonyMapFixture.elise, HarmonyMapFixture.bach] {
            let drawn = HarmonySchemeLayout.layout(try stretch(json), in: rooms[1], metrics: metrics)
            let home = try XCTUnwrap(drawn.nodes.first), tension = try XCTUnwrap(drawn.nodes.dropFirst().first)
            XCTAssertEqual(home.center.y, tension.center.y, accuracy: 0.001)
            XCTAssertLessThan(home.center.x, tension.center.x)
        }
    }

    func testTheBridgeBetweenHomeAndTensionStandsOnTheirLine() throws {
        // Bach: C → Dm → G three times, C → G never straight: Dm carries the music on the middle line.
        let drawn = HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.bach), in: rooms[0], metrics: metrics)
        let home = try XCTUnwrap(drawn.node("c1")), bridge = try XCTUnwrap(drawn.node("c3"))
        XCTAssertEqual(bridge.center.y, home.center.y, accuracy: 0.001)
        let above = try XCTUnwrap(drawn.node("c4")), below = try XCTUnwrap(drawn.node("c6"))
        XCTAssertNotEqual(above.center.y, home.center.y)
        XCTAssertNotEqual(below.center.y, home.center.y)
    }

    func testANodeIsSizedByTheBarsItHolds() throws {
        let drawn = HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.elise), in: rooms[0], metrics: metrics)
        let am = try XCTUnwrap(drawn.node("c1")), e = try XCTUnwrap(drawn.node("c2")), c = try XCTUnwrap(drawn.node("c3"))
        XCTAssertGreaterThan(am.radius, e.radius)
        XCTAssertGreaterThan(e.radius, c.radius)
        XCTAssertGreaterThanOrEqual(c.radius * 2, metrics.touch * 0.9, "the lightest still a fingertip where the room allows")
    }

    func testAStepBothWaysIsTwoCurvesApartTheStrongestNamedTheRarePale() throws {
        let drawn = HarmonySchemeLayout.layout(try stretch(HarmonyMapFixture.elise), in: rooms[0], metrics: metrics)
        let there = try XCTUnwrap(drawn.arrows.first { $0.step == 0 }), back = try XCTUnwrap(drawn.arrows.first { $0.step == 1 })
        let middle = (there.start.y + there.end.y) / 2
        XCTAssertTrue((there.point(0.5).y - middle) * (back.point(0.5).y - middle) < 0, "one above the line, one below")
        XCTAssertNotNil(there.label)
        XCTAssertNotNil(back.label)
        XCTAssertGreaterThan(there.width, drawn.arrows.first { $0.step == 2 }?.width ?? 0, "width by how often")
        XCTAssertEqual(drawn.arrows.filter(\.pale).map(\.step), [2, 3, 4], "heard once: pale")
        XCTAssertNil(drawn.arrows.first { $0.step == 2 }?.label, "«1 раз» left unsaid")
    }

    func testADescentHasABeadPerChordStruckHomeAtTheStartTensionAtTheEnd() throws {
        let stretch = try stretch(HarmonyMapFixture.chopin)
        let drawn = HarmonySchemeLayout.layout(stretch, in: rooms[0], metrics: metrics)
        XCTAssertEqual(drawn.beads.map(\.entry), Array(1...15), "the first, on Em, and the last, on B7, are their nodes")
        let home = try XCTUnwrap(drawn.node("e1")), tension = try XCTUnwrap(drawn.node("b1"))
        XCTAssertLessThan(home.center.x, drawn.zones[1].minX)
        XCTAssertGreaterThan(tension.center.x, drawn.zones[1].maxX)
        XCTAssertLessThan(home.center.y, tension.center.y, "the bass starts high and ends low")
        let ys = drawn.beads.map(\.center.y)
        XCTAssertEqual(ys, ys.sorted(), "lower notes lower down")
        XCTAssertEqual(drawn.beads.filter(\.named).map { stretch.beads[$0.entry].symbol }, ["E7", "Am7", "F♯m7♭5", "D7", "Dm7"].map(Optional.init),
                       "named only where music-core is sure, while there is room")
        XCTAssertEqual(drawn.arrows.map(\.step), [0], "only the way home")
        XCTAssertEqual(drawn.line.count, drawn.beads.count + 2)
    }

    func testACrowdedStretchStillLiesCalm() {
        let ids = (1...12).map { "c\($0)" }
        let zones = ["home", "home", "tension", "tension"] + Array(repeating: "aside", count: 8)
        let chords = zip(ids, zones).enumerated().map { index, pair in
            HarmonyMap.Chord(id: pair.0, symbol: "X\(index)", variants: [], name: "", degree: "", function: "none", zone: pair.1,
                             pull: index == 6 ? "G" : nil, bars: 12 - index, first: .init(onset: 0, end: 720, firstBar: 1, lastBar: 1),
                             voicing: [60])
        }
        let steps = ids.indices.dropLast().map { HarmonyMap.Step(from: ids[$0], to: ids[$0 + 1], count: 1 + $0 % 4, move: nil) }
            + [HarmonyMap.Step(from: "c3", to: "c1", count: 6, move: nil)]
        let crowded = HarmonyMap.Stretch(id: "h1", section: "s", label: "A", sameAs: nil, passage: .init(onset: 0, end: 7200, firstBar: 1, lastBar: 10),
                                         lead: "", kind: "web", key: "", chords: chords, steps: steps, moves: [], order: [], descent: nil)
        for room in rooms {
            let drawn = HarmonySchemeLayout.layout(crowded, in: room, metrics: metrics)
            XCTAssertEqual(drawn.nodes.count, 12)
            assertCalm(drawn, "crowded \(Int(room.width))")
            XCTAssertLessThanOrEqual(drawn.arrows.compactMap(\.label).count, 4, "at most four counts said")
        }
    }

    func testAnUnclearStretchOrNoRoomDrawsNothing() throws {
        let unclear = try XCTUnwrap(try JSONDecoder().decode(HarmonyMap.self, from: Data(HarmonyMapFixture.elise.utf8)).stretches[1])
        XCTAssertTrue(HarmonySchemeLayout.layout(unclear, in: rooms[0], metrics: metrics).nodes.isEmpty)
        let elise = try stretch(HarmonyMapFixture.elise)
        XCTAssertTrue(HarmonySchemeLayout.layout(elise, in: .zero, metrics: metrics).nodes.isEmpty)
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
}
