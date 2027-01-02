import XCTest

@testable import MotiffLab

/// «Гармония и строение» and the sheet of a chord (PolkaHarmony, PolkaOwnChord; brief 4.6.6, 4.7.17; canvas B-03, B-18, O-05): what the kept answers
/// read as, the keyboard, what is heard of the reference, and a chord set and taken back in a piece.
@MainActor
final class PolkaHarmonyTests: XCTestCase {
    func testTheKeptAnswersDecode() throws {
        let key = try XCTUnwrap(FacadeAnswerFixturesTests.answers("harmony", call: "structure.key").first).text
        let keys = try XCTUnwrap(FacadeAnswer.decode(PlaceKeyAnswer.self, key, of: "structure.key")).keys
        XCTAssertEqual(keys.map(\.mode), ["minor"])
        XCTAssertEqual(keys.first?.state, .notes)
        let sheets = try FacadeAnswerFixturesTests.answers("harmony", call: "ownReading.chord")
            .map { try XCTUnwrap(FacadeAnswer.decode(OwnChordAnswer.self, $0.text, of: "ownReading.chord")) }
        XCTAssertEqual(sheets.map(\.sounding), [[71, 72, 74, 75, 76], [71, 72, 74, 75, 76]])
        XCTAssertEqual(sheets[0].types.count, 10)
        XCTAssertNil(sheets[0].own)
        XCTAssertEqual(sheets[1].own?.chord, ChordChoice(step: 5, alter: 0, type: "minor"))
        XCTAssertEqual(sheets[1].first, sheets[1].own?.chord, "the sheet opens with the chord the musician set")
        let edited = try XCTUnwrap(FacadeAnswerFixturesTests.answers("harmony", call: "ownReading.edit").first).text
        XCTAssertEqual(FacadeAnswer.decode(OwnReadingAnswer.self, edited, of: "ownReading")?.chords.map(\.symbol), ["Am"])
        let round = try XCTUnwrap(FacadeAnswerFixturesTests.answers("harmony", call: "playback.chords").first).text
        XCTAssertEqual(FacadeAnswer.decode(ChordRoundAnswer.self, round, of: "playback.chords")?.bars.map(\.own), [false, true, false])
    }

    func testAChordsSymbolIsPutTogetherOfItsParts() {
        XCTAssertEqual(PolkaChordParts.symbol(step: 5, alter: 0, suffix: "m"), "Am")
        XCTAssertEqual(PolkaChordParts.symbol(step: 2, alter: -1, suffix: "7"), "E♭7")
        XCTAssertEqual(PolkaChordParts.symbol(step: 3, alter: 1, suffix: nil), "F♯")
    }

    /// B-18: from the lowest key that sounds, twelve white ones; further where the sound goes further, and from a white key before a black one.
    func testTheKeyboardHoldsAllThatSounds() {
        let board = PolkaChordKeys.range(of: [45, 52, 57])
        XCTAssertEqual([board.lowest, board.whites.count], [45, 12])
        let wide = PolkaChordKeys.range(of: [46, 90])
        XCTAssertEqual([wide.lowest, wide.highest], [45, 91])
        XCTAssertEqual(PolkaChordKeys.range(of: [66]).lowest, 65)
    }

    func testAScaleIsHeardAtThePlaceAndWithinThePiece() {
        let notes = [0.0, 240, 480].map { PlaybackNote(onset: $0, duration: 240, pitch: 60, velocity: 80) }
        let here = PolkaReferenceHeard.pass(notes, at: 1_000, within: 9_000)
        XCTAssertEqual(here.bars, 1_000..<1_720)
        XCTAssertEqual(here.notes.map(\.onset), [1_000, 1_240, 1_480])
        XCTAssertEqual(PolkaReferenceHeard.pass(notes, at: 8_900, within: 9_000).bars, 8_280..<9_000, "the piece ends before it")
        XCTAssertEqual(PolkaReferenceHeard.pass(notes, at: 100, within: 300).bars.lowerBound, 0)
    }

    /// «Поправить аккорд в 8.» opens 8. at once; «Поправить аккорд» of several bars lets the musician choose.
    func testTheWayToAChordOpensTheBarItNames() {
        func bar(_ number: Int, _ state: ChordRoundAnswer.Bar.State) -> ChordRoundAnswer.Bar {
            ChordRoundAnswer.Bar(bar: number, onset: Double(number), end: Double(number + 1), state: state, symbol: "", name: "")
        }
        let bars = [bar(0, .unnamed), bar(7, .chord), bar(8, .unnamed)]
        XCTAssertEqual(PolkaCorrectChord.unnamed(bars), 8, "a pickup has no number to open by")
        XCTAssertEqual(PolkaCorrectChord.opens(bars, named: 8), 8)
        XCTAssertNil(PolkaCorrectChord.opens(bars, named: nil))
        XCTAssertEqual(PolkaCorrectChord.opens([bars[1]], named: nil), 7)
    }

    /// «Отменить» of the sections' marking takes back what was marked and never a chord, also one set since.
    func testTheMarkingsUndoLeavesTheChords() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let own = kit.session.offers.structure.own, place = kit.units[0].onset..<kit.units[0].end
        func chord(_ step: Int) -> [String: Any] {
            ["chord": ["places": [HarmonyCalls.fields(place)], "step": step, "alter": 0, "type": "minor"], "now": "2027-01-02T09:00:00Z"]
        }
        let first = await own.editChord(chord(5))
        XCTAssertTrue(first)
        XCTAssertFalse(own.canUndo, "a chord is no step of the marking")
        await own.edit(["sectionFrom": kit.units[1].onset])
        let second = await own.editChord(chord(4))
        XCTAssertTrue(second)
        let undone = await own.step(redo: false)
        XCTAssertTrue(undone)
        XCTAssertEqual(own.sections, [])
        XCTAssertEqual(own.chords.map(\.symbol), ["Gm"])
        let redone = await own.step(redo: true)
        XCTAssertTrue(redone)
        XCTAssertEqual(own.sections.count, 1)
        XCTAssertEqual(own.chords.map(\.symbol), ["Gm"])
    }

    /// The app's reading asked back where no chord was set: the sheet goes on as it opened, never empty.
    func testTheAppsReadingAskedBackWhereItStandsLeavesTheSheetWhole() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let chord = kit.session.offers.harmony.chord
        chord.open(bar: 1)
        await until { chord.chosen != nil }
        let chosen = chord.chosen
        chord.clear()
        await until(1) { chord.chosen != chosen }
        XCTAssertEqual(chord.chosen, chosen)
    }

    func testAChordSaidStandsInThePieceAndGoesAtTheMusiciansWord() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let harmony = kit.session.offers.harmony, chord = harmony.chord, chords = kit.session.tools.chords
        let place = kit.units[0]
        await kit.session.score.select(place.onset, place.end)
        harmony.show(true)
        await until { harmony.read != nil && !chords.bars.isEmpty }
        XCTAssertEqual(harmony.read?.ticks, place.onset..<place.end)
        XCTAssertEqual(harmony.read?.keys.isEmpty, false)
        let bar = try XCTUnwrap(chords.bars.first { $0.bar > 0 && $0.state != .silent }).bar
        chord.open(bar: bar)
        await until { chord.chosen != nil }
        XCTAssertFalse(chord.stands, "nothing is set by itself")
        let set = ChordChoice(step: 3, alter: 1, type: "minor")
        chord.chosen = set
        XCTAssertEqual(chord.symbol, "F♯m")
        chord.put()
        await until { chord.stands && chords.bars.contains { $0.own } }
        XCTAssertEqual(chords.bars.first { $0.own }?.symbol, "F♯m", "the round sounds it, and it stands over the notes")
        chord.clear()
        await until { chord.sheet?.own == nil && chord.chosen != nil && !chords.bars.contains { $0.own } }
        XCTAssertNotEqual(chord.chosen, set, "the app's reading is back")
        harmony.show(false)
        await until { harmony.read == nil }
        XCTAssertNil(harmony.read)
    }
}
