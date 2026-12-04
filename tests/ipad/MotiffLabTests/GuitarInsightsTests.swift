import XCTest

@testable import MotiffLab

/// Insights «Гитара» and the cards a tap opens on a guitar version (version 1.9, и-3; UX «Гитара в приложении»; the mockups
/// g4-insights and g5-note): the engine's facts in the one stream under their own lens, a fact's places ringed as any
/// fact's, the facts told only as the version changes, and the cards at a tablature's note (its places) and at a chord
/// name (its shape, the chord it sounds under a capo). The page's part (what a tap finds, the tablature ringed):
/// tests/shared/page-guitar.test.mjs.
@MainActor
final class GuitarInsightsTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "GuitarInsightsTests"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    /// Für Elise's guitar version as music-core answers it (tests/contracts/facade-answers/guitar.view.json).
    private func elise() throws -> GuitarViewAnswer {
        let (_, kept) = try XCTUnwrap(FacadeAnswerFixturesTests.answers("guitar.view").first)
        return try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, kept, of: "guitar.view"))
    }

    private let pages = ShownPages(pages: [], timemap: "[]", screen: false, changed: false)

    /// The version's facts are the stream's «Гитара» group: inferred, music-core's words, with the places they name; the
    /// lens is offered while they show; a fact's places are chosen as any fact's; another version without the fact
    /// chosen puts it away, and the piano's notes take the lens away (E-guitar-21).
    func testTheVersionsFactsAreTheStreamsGuitarGroup() throws {
        let answer = try elise()
        let insights = InsightsController()
        XCTAssertEqual(insights.lenses, [], "no selection read, no guitar version: nothing to filter")
        insights.showGuitar(answer.facts)
        XCTAssertEqual(insights.guitar.map(\.id), answer.facts.map(\.id))
        XCTAssertEqual(Set(insights.guitar.map(\.lens)), [Fact.guitarLens])
        XCTAssertEqual(Set(insights.guitar.map(\.certainty)), ["inferred"], "the engine's choices, never the notes'")
        XCTAssertEqual(insights.guitar.map(\.text), answer.facts.map(\.text), "music-core's words, none of the app's")
        XCTAssertFalse(insights.guitar.contains { $0.hasEvidence }, "music-core states no evidence for them")
        XCTAssertEqual(insights.lenses, [Fact.guitarLens])

        let folded = try XCTUnwrap(insights.guitar.first { $0.id == "guitar.folded" })
        XCTAssertEqual(folded.places.first?.noteIds.count, 20)
        insights.choose(folded)
        XCTAssertEqual(insights.chosen?.places, folded.places, "its places ring on the score as any fact's")

        insights.filter(Fact.guitarLens)
        XCTAssertEqual(insights.guitarShown.count, answer.facts.count)
        insights.filter("harmony")
        XCTAssertEqual(insights.guitarShown, [], "another lens leaves the guitar's out")
        insights.filter(Fact.guitarLens)

        insights.showGuitar(answer.facts)
        XCTAssertEqual(insights.chosen?.fact, folded, "the same version again keeps the fact chosen")
        insights.showGuitar(answer.facts.filter { $0.id != "guitar.folded" })
        XCTAssertNil(insights.chosen, "a version that no longer states it puts its rings away")
        XCTAssertEqual(insights.lens, Fact.guitarLens)
        insights.showGuitar([])
        XCTAssertEqual(insights.lens, nil, "the piano's notes: no «Гитара» to filter to")
        XCTAssertEqual(insights.lenses, [])
    }

    /// The facts are told as the version on the page changes, not at each render of the same one; the piano's notes tell
    /// none; another piece opened tells none either.
    func testTheFactsAreToldOnlyWhenTheVersionChangesThem() throws {
        let answer = try elise()
        let model = GuitarViewModel(defaults: defaults)
        var told: [[String]] = []
        model.factsShown = { told.append($0.map(\.id)) }
        _ = model.showing(pages, answer: answer, request: "a")
        _ = model.showing(pages, answer: answer, request: "a")
        XCTAssertEqual(told, [answer.facts.map(\.id)])
        _ = model.showing(pages, answer: nil, request: nil)
        XCTAssertEqual(told.last, [])
        _ = model.showing(pages, answer: answer, request: "a")
        model.open("other")
        XCTAssertEqual(told.count, 4)
        XCTAssertEqual(told.last, [])
    }

    /// «Пальцы» (v1.10): the version asked with them states `guitar.positions` (where and how often the hand moves), which
    /// the «Гитара» group lists with its places as any of the version's facts; «Пальцы» off, the fact goes, its rings with it.
    func testThePositionsFactShowsWithTheFingers() throws {
        let answers = try FacadeAnswerFixturesTests.answers("guitar.view")
        let plain = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[0].text, of: "guitar.view"))
        let fingers = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[1].text, of: "guitar.view"))
        let insights = InsightsController()
        let model = GuitarViewModel(defaults: defaults)
        model.factsShown = { insights.showGuitar($0) }
        _ = model.showing(pages, answer: fingers, request: "fingers")
        let positions = try XCTUnwrap(insights.guitar.first { $0.id == "guitar.positions" })
        XCTAssertEqual(positions.certainty, "inferred", "the engine's, never the notes'")
        XCTAssertFalse(positions.places.isEmpty, "the places where the hand moves, each ringed")
        insights.choose(positions)
        XCTAssertEqual(insights.chosen?.places, positions.places)
        _ = model.showing(pages, answer: plain, request: "plain")
        XCTAssertFalse(insights.guitar.contains { $0.id == "guitar.positions" })
        XCTAssertNil(insights.chosen, "its rings go with it")
    }

    /// A tablature's note tapped opens its card at it with its place and the others music-core found; a note the version
    /// does not play opens none; the card follows its mark, and goes with the version (another version, the piano's
    /// notes, another piece).
    func testATabNoteTappedOpensItsPlacesAndGoesWithTheVersion() throws {
        let answer = try elise()
        let model = GuitarViewModel(defaults: defaults)
        _ = model.showing(pages, answer: answer, request: "a")
        let note = try XCTUnwrap(answer.notes.first)
        XCTAssertTrue(model.pickNote(note.id, at: CGPoint(x: 10, y: 20)))
        guard case .note(let picked)? = model.card?.subject else { return XCTFail("the note's card") }
        XCTAssertEqual(picked.position, note.position)
        XCTAssertEqual(picked.alternatives, note.alternatives)
        XCTAssertFalse(picked.alternatives.isEmpty, "Für Elise's E is played on other strings too")
        XCTAssertTrue(model.moveCard(to: CGPoint(x: 30, y: 40)))
        XCTAssertEqual(model.card?.at, CGPoint(x: 30, y: 40))

        XCTAssertFalse(model.pickNote("no-such-note", at: .zero))
        _ = model.showing(pages, answer: answer, request: "a")
        XCTAssertNotNil(model.card, "a render of the same version keeps it")
        _ = model.showing(pages, answer: answer, request: "b")
        XCTAssertNil(model.card, "another version's note")
        XCTAssertFalse(model.moveCard(to: .zero), "no card to move")

        _ = model.showing(pages, answer: nil, request: nil)
        XCTAssertFalse(model.pickNote(note.id, at: .zero), "the piano's notes have no tablature")
    }

    /// A chord name tapped opens the shape the hand holds and, under a capo, the chord it sounds; a place the answer has no
    /// chord at opens none.
    func testAChordNameTappedOpensItsShapeAndWhatItSounds() throws {
        let answer = try elise()
        let model = GuitarViewModel(defaults: defaults)
        _ = model.showing(pages, answer: answer, request: "a")
        XCTAssertTrue(model.pickChord(0, at: .zero))
        guard case let .chord(chord, shape, capo)? = model.card?.subject else { return XCTFail("the chord's card") }
        XCTAssertEqual(chord.shape, "Am")
        XCTAssertEqual(shape?.frets, answer.shapes.first { $0.name == "Am" }?.frets)
        XCTAssertEqual(capo, 0)
        XCTAssertFalse(model.pickChord(answer.chords.count, at: .zero))

        let capoed = GuitarViewAnswer(mei: "", capo: .init(fret: 2, auto: true), chords: [.init(symbol: "Bm", shape: "Am", uncertain: false)],
                                      shapes: [.init(name: "Am", frets: [nil, 0, 2, 2, 1, 0])], facts: [])
        _ = model.showing(pages, answer: capoed, request: "capo")
        XCTAssertTrue(model.pickChord(0, at: .zero))
        guard case let .chord(sounding, _, fret)? = model.card?.subject else { return XCTFail("the chord's card under the capo") }
        XCTAssertEqual([sounding.shape, sounding.symbol], ["Am", "Bm"])
        XCTAssertEqual(fret, 2)
    }

    /// The workspace hands Insights the version's facts as the page shows it and as it goes; concert mode puts a card at a
    /// note away, as every card the player opened (E-concert-1, E-guitar-25).
    func testTheWorkspaceTellsInsightsAndConcertModePutsTheCardAway() throws {
        let answer = try elise()
        let workspace = ScoreWorkspace(piece: OpenPiece(id: 7, title: "Für Elise", pages: [], timemap: ""))
        workspace.wire()
        _ = workspace.score.guitar.showing(pages, answer: answer, request: "a")
        XCTAssertEqual(workspace.insights.guitar.map(\.id), answer.facts.map(\.id))
        XCTAssertTrue(workspace.score.guitar.pickNote(try XCTUnwrap(answer.notes.first).id, at: .zero))
        workspace.concertChanged(true)
        XCTAssertNil(workspace.score.guitar.card)
        workspace.concertChanged(false)
        _ = workspace.score.guitar.showing(pages, answer: nil, request: nil)
        XCTAssertEqual(workspace.insights.guitar, [])
    }

    /// The diagram starts where music-core says (`baseFret`, read with the shape and told the page's legend too), and
    /// VoiceOver reads it string by string.
    func testTheChordDiagramStartsWhereMusicCoreSaysAndIsRead() throws {
        let answer = try elise()
        XCTAssertEqual(answer.shapes.map(\.baseFret), [1, 1], "Für Elise's open shapes start at the nut")
        let model = GuitarViewModel(defaults: defaults)
        let high = GuitarViewAnswer(mei: "", capo: .init(fret: 0, auto: true), chords: [.init(symbol: "D", shape: "D", uncertain: false)],
                                    shapes: [.init(name: "D", frets: [nil, 5, 7, 7, 7, 5], baseFret: 5)], facts: [])
        _ = model.showing(pages, answer: high, request: "high")
        let legend = try XCTUnwrap(model.page(UIText(language: "en"))["legend"] as? [String: Any])
        XCTAssertEqual((legend["shapes"] as? [[String: Any]])?.first?["baseFret"] as? Int, 5, "the legend draws from the same fret")
        let words = ChordDiagram.words([nil, 0, 2, 2, 1, 0], UIText(language: "en"))
        XCTAssertEqual(words, "string 6 not played; string 5, open; string 4, fret 2; string 3, fret 2; string 2, fret 1; string 1, open")
    }
}
