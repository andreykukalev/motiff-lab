import XCTest

@testable import MotiffLab

/// «Как устроена», the musician's own sections and the app's version of them (PolkaStructure, PolkaSectionMarking, PolkaOwnReading; brief 4.7.1, 4.7.8;
/// canvas VP-01…VP-12, VP-17): what the kept answers read as, how far an edge goes, where the marks stand, and the marking with a piece.
@MainActor
final class PolkaStructureTests: XCTestCase {
    private let text = UIText(language: "ru")

    // MARK: - The answers

    func testTheKeptAnswersDecode() throws {
        let kept = try FacadeAnswerFixturesTests.answers("structure", call: "structure")
        let first = try XCTUnwrap(FacadeAnswer.decode(StructureAnswer.self, try XCTUnwrap(kept.first).text, of: "structure"))
        XCTAssertEqual(first.printed.key?.state, .notes)
        XCTAssertEqual([first.printed.meter, first.printed.tempo], ["3/8", "Poco moto"])
        let counts = try FacadeAnswerFixturesTests.answers("structure", call: "structure.count")
            .map { try XCTUnwrap(FacadeAnswer.decode(StructureCount.self, $0.text, of: "structure.count")) }
        XCTAssertEqual([counts.first?.novelty?.new, counts.first?.novelty?.bars], [41, 106])
        XCTAssertEqual(counts.map { $0.novelty?.sections.count }, [0, 1])
        XCTAssertEqual(counts.first?.guess, true)
        let guess = try XCTUnwrap(FacadeAnswer.decode(SectionGuessAnswer.self, try XCTUnwrap(FacadeAnswerFixturesTests.answers("structure", call: "structure.guess").first).text, of: "structure.guess"))
        XCTAssertEqual(guess.sections.map(\.letter), ["A", "B", "A", "C", "A"])
        XCTAssertEqual(guess.sections.last?.end, 75_600)
        XCTAssertEqual(guess.differences, [])
        let own = try XCTUnwrap(FacadeAnswer.decode(OwnReadingAnswer.self, try XCTUnwrap(FacadeAnswerFixturesTests.answers("structure", call: "ownReading").last).text, of: "ownReading"))
        XCTAssertEqual(own.sections.map(\.ticks), [0..<75_600])
        XCTAssertNil(own.sections[0].name)
    }

    // MARK: - An edge

    private func section(_ ticks: Range<Double>, _ name: String? = nil) -> OwnReadingAnswer.Section {
        OwnReadingAnswer.Section(onset: ticks.lowerBound, end: ticks.upperBound, address: "", addressSpoken: "", name: name)
    }

    func testAnEdgeStaysBetweenTheOnesBesideIt() {
        let sections = [section(0..<400), section(400..<800), section(1_000..<1_200)]
        func allows(_ edge: Double, _ to: Double) -> Bool { PolkaSectionMarking.room(of: edge, in: sections)?.contains(to) == true }
        XCTAssertEqual([0, 10, 790, 800].map { allows(400, $0) }, [false, true, true, false], "both sections keep some of their music")
        XCTAssertEqual([400, 401, 1_000, 1_001].map { allows(800, $0) }, [false, true, true, false], "as far as the next one's start")
        XCTAssertEqual([799, 800, 1_199, 1_200].map { allows(1_000, $0) }, [false, true, true, false])
        XCTAssertTrue(allows(0, 0))
        XCTAssertNil(PolkaSectionMarking.room(of: 500, in: sections), "no edge there")
    }

    func testTheButtonsMoveAnEdgeANote() {
        let sections = [section(0..<400), section(400..<800)], notes = [0.0, 300, 400, 450, 800]
        XCTAssertEqual(PolkaSectionMarking.next(400, by: 1, over: notes, in: sections), 450)
        XCTAssertEqual(PolkaSectionMarking.next(400, by: -1, over: notes, in: sections), 300)
        XCTAssertNil(PolkaSectionMarking.next(800, by: 1, over: notes, in: sections), "past the piece's end there is none")
    }

    func testAnEdgeLedMovesBothSections() {
        let sections = [section(0..<400), section(400..<800)]
        XCTAssertEqual(PolkaSectionMarking.shown(sections, edge: .init(from: 400, to: 300, led: true)), [0..<300, 300..<800])
        XCTAssertEqual(PolkaSectionMarking.shown(sections, edge: nil), [0..<400, 400..<800])
    }

    // MARK: - Where things stand

    /// Two lines of one bar, 100 wide, a note at the bar's start and its middle.
    private let bars = PolkaWholeBars(bars: (0..<2).map { index in
        let tick = Double(index) * 100, top = Double(index) * 100 + 40
        return PolkaWholeBars.Bar(tick: tick, end: tick + 100, line: index, frame: CGRect(x: 0, y: top, width: 100, height: 20), above: top - 5, below: top + 25,
                                  times: [.init(tick: tick, x: 10), .init(tick: tick + 50, x: 60), .init(tick: tick + 100, x: 100)])
    })

    func testAFingerFindsTheNearestNoteOfTheNearestLine() {
        XCTAssertEqual(bars.moments, [0, 50, 100, 150, 200])
        XCTAssertEqual(bars.moment(nearest: CGPoint(x: 55, y: 64)), 50)
        XCTAssertEqual(bars.moment(nearest: CGPoint(x: 20, y: 130)), 100)
        XCTAssertEqual(bars.edge(100, opens: true), CGPoint(x: 10, y: 164), "a section starts on its own line")
        XCTAssertEqual(bars.edge(100, opens: false), CGPoint(x: 100, y: 64), "and the one before ends on its own")
    }

    func testASectionsNameStandsWhereItHasRoom() {
        let pen = PolkaWholePen(bars: bars, numbers: [])
        let lines = [CGRect(x: 80, y: 0, width: 20, height: 4), CGRect(x: 0, y: 100, width: 100, height: 4)]
        XCTAssertEqual(pen.named(lines, width: 50)?.line, 1, "past a first line too short for it")
        XCTAssertEqual(pen.named(lines, width: 2)?.line, 0)
        XCTAssertEqual(pen.named(lines, width: 500)?.line, 1, "with room nowhere, on the longest")
        XCTAssertNil(pen.named([], width: 2))
    }

    func testTheMagnifierStandsOverTheEdgeOrUnderIt() {
        let sheet = CGSize(width: 900, height: 1_000)
        let over = PolkaWholeLens.corner(over: CGPoint(x: 450, y: 500), lines: 480...520, sheet: sheet, seen: 0...1_000)
        XCTAssertEqual(over, CGPoint(x: 450 - PolkaMeasure.wholeLensWidth / 2, y: 480 - PolkaSpace.lg - PolkaMeasure.wholeLensHeight))
        let under = PolkaWholeLens.corner(over: CGPoint(x: 5, y: 500), lines: 480...520, sheet: sheet, seen: 400...1_000)
        XCTAssertEqual(under.x, 0, "never past the sheet's side")
        XCTAssertGreaterThan(under.y, 520)
    }

    /// O-06: the sections are said with their names and stand in the phrases' stead; alone while they are marked.
    func testTheSectionsAreToldAndExplained() {
        let marks = PolkaWholeMarks(sections: [OwnReadingAnswer.Section(onset: 100, end: 300, address: "2–3", addressSpoken: "такты 2–3", name: "Тема")], place: 0..<100)
        XCTAssertEqual(marks.kinds, [.sections, .place])
        XCTAssertEqual(marks.words(of: 100..<200, beats: BarBeats(), text), "начинается раздел: Тема, такты 2–3")
        XCTAssertEqual(marks.words(of: 200..<300, beats: BarBeats(), text), "")
        XCTAssertEqual(marks.sectionsAlone.kinds, [.sections])
    }

    // MARK: - The panel

    func testTheVersionsPanelGoesWithTheWholePiece() {
        XCTAssertTrue(PolkaPieceScreen.Panel.sectionGuess.isOfWhole)
        XCTAssertNil(PolkaPieceScreen.Panel.sectionGuess.stepBack, "it is a way of its own, from the foot too")
    }

    // MARK: - With a piece

    /// Every step of test 74: a section marked, named, moved, taken back, and the version of the app that changes nothing by itself.
    func testSectionsAreMarkedNamedMovedAndTakenBack() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let structure = kit.session.offers.structure, own = structure.own, marking = structure.marking
        structure.whole(shows: true)
        await until { structure.count != nil }
        XCTAssertEqual(own.sections, [])
        marking.begin()
        let second = kit.units[0].end
        marking.touched(second..<second + 1)
        await until { marking.section != nil }
        XCTAssertEqual(marking.section?.onset, second, "it stands where it was put")
        let end = try XCTUnwrap(marking.section?.end)
        marking.startNaming()
        marking.finishNaming("  Тема ")
        await until { own.sections.first?.name != nil }
        XCTAssertEqual(own.sections.map(\.name), ["Тема"])
        marking.take(edge: second)
        marking.lead(to: second + 480)
        XCTAssertEqual(marking.stands, second + 480..<end)
        marking.leave()
        await until { own.sections.first?.onset == second + 480 && marking.edge == nil }
        XCTAssertEqual(own.sections.map(\.ticks), [second + 480..<end])
        XCTAssertEqual(marking.section?.name, "Тема", "the section moved is still the chosen one, by its own name")
        marking.step(redo: false)
        await until { own.sections.first?.onset == second }
        XCTAssertTrue(own.canRedo)
        structure.panel(.structure)
        XCTAssertFalse(marking.on, "a panel ends the marking")
        XCTAssertEqual(own.sections.count, 1, "and what is marked stays")
        await until { structure.count?.novelty?.sections.count == 1 }
        XCTAssertEqual(structure.count?.novelty?.sections.first?.name, "Тема")
    }

    func testTheAppsVersionNeverRunsOverTheMusiciansSections() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let structure = kit.session.offers.structure, own = structure.own
        structure.whole(shows: true)
        await until { structure.count != nil }
        XCTAssertTrue(structure.takesWhole)
        await own.edit(["section": ["onset": 0, "end": kit.units[0].end, "name": "Тема"]])
        XCTAssertFalse(structure.takesWhole)
        structure.take(SectionGuessAnswer.Section(letter: "A", onset: 0, end: kit.units[0].end, address: "", addressSpoken: ""))
        await own.edit(["sectionFrom": 0])
        XCTAssertEqual(own.sections.map(\.name), ["Тема"])
        await own.step(redo: false)
        XCTAssertEqual(own.sections, [], "a change that changes nothing is no step to take back")
    }

    func testQuickTouchesOfTheButtonsGoOnFromOneAnother() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let own = kit.session.offers.structure.own, marking = kit.session.offers.structure.marking
        let second = kit.units[0].end, notes = [second, second + 240, second + 480]
        await own.edit(["sectionFrom": second])
        marking.take(edge: second)
        marking.move(edge: second, by: 1, over: notes)
        marking.move(edge: second, by: 1, over: notes)
        await until { own.sections.first?.onset == second + 480 }
        XCTAssertEqual(marking.edge, .init(from: second + 480, to: second + 480))
    }

    func testANameBeingWrittenIsKeptAsTheMarkingEnds() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let own = kit.session.offers.structure.own, marking = kit.session.offers.structure.marking
        await own.edit(["sectionFrom": 0])
        marking.begin()
        marking.choose(at: 0)
        marking.startNaming()
        marking.name = "Кода"
        marking.end()
        await until { own.sections.first?.name == "Кода" }
        XCTAssertFalse(marking.on)
    }

    func testASecondTouchTakesTheColourOff() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let structure = kit.session.offers.structure
        structure.touch(.new)
        XCTAssertEqual(structure.tint, .new)
        structure.touch(.repeats)
        XCTAssertEqual(structure.tint, .repeats)
        structure.touch(.repeats)
        XCTAssertNil(structure.tint)
    }
}
