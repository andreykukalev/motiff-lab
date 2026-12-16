import XCTest

@testable import MotiffLab

/// The pill's tempo (version 0.5.4, #511 section 17; version 0.5.5, #521 section 12): the piece tempo, one source of truth,
/// apart from the playback pace (1 % steps from 25 % to 150 %), which changes only the speed heard; dotted quarters in 6/8.
@MainActor
final class TempoTests: XCTestCase {
    /// The tempo of a playback answer's "tempos" and "tempo", typed as `PlaybackAnswer` types them.
    private struct Tempos: Decodable {
        let tempos: [PlaybackAnswer.TempoChange]
        let tempo: PlaybackAnswer.StartTempo?
    }

    private func reading(_ json: String) -> TempoReading? {
        guard let answer = try? JSONDecoder().decode(Tempos.self, from: Data(json.utf8)) else { return nil }
        return TempoReading.read(answer.tempo, first: answer.tempos.first)
    }

    func testTheTempoChangesIn1PercentStepsWithin25To150AndTellsTheEngineOnlyWhenItChanged() {
        let tempo = TempoSetting()
        var sent: [Int] = []
        tempo.changed = { sent.append($0) }

        tempo.percent = 77
        tempo.percent += 1
        tempo.percent = 400
        tempo.percent = 150
        tempo.percent = 3

        XCTAssertEqual(tempo.percent, 25)
        XCTAssertEqual(sent, [77, 78, 150, 25])
        XCTAssertEqual(TempoReading.clamped(151), 150)
        XCTAssertEqual(TempoReading.steps, [50, 60, 70, 80, 90, 100, 110])
    }

    func testIn6Over8TheTempoIsReadAndTypedInDottedQuarters() throws {
        let compound = try XCTUnwrap(reading("""
            {"tempos": [{"at": 0, "microsecondsPerQuarter": 666667, "source": "notated"}],
             "tempo": {"perMinute": 90, "source": "notated", "beat": "dottedQuarter", "beatsPerMinute": 60,
                       "piece": {"perMinute": 90, "source": "notated", "beatsPerMinute": 60}, "player": null}}
            """))
        XCTAssertEqual(compound.note, "♩.")
        XCTAssertEqual(compound.pieceText, "♩. = 60")
        XCTAssertEqual(compound.heardText(at: 100), "♩. 60")
        XCTAssertEqual(compound.heard(at: 50), 30)
        // The printed "♩. = 61" is kept as 92 quarter notes a minute.
        XCTAssertEqual(compound.quarterNotes(61), 92)
        XCTAssertTrue(compound.canSet(200))
        XCTAssertFalse(compound.canSet(201))
    }

    /// Brief 4.4.5, the owner's answer 2 of 7.22: a tempo of one's own is typed in the piece's beat, is taken as its
    /// percent of the piece's tempo within 25 to 150 %, and outside it is not taken, with the bound it passed.
    func testATempoOfOnesOwnIsItsPercentWithinThePacesRangeAndOutsideItSaysTheBoundPassed() throws {
        let piece = try XCTUnwrap(reading("""
            {"tempos": [{"at": 0, "microsecondsPerQuarter": 833333, "source": "notated"}],
             "tempo": {"perMinute": 72, "source": "notated", "beat": "quarter", "beatsPerMinute": 72,
                       "piece": {"perMinute": 72, "source": "notated", "beatsPerMinute": 72}, "player": null}}
            """))
        // The bounds are the tempos «Скорость» says at 25 % and at 150 %.
        XCTAssertEqual(piece.heardRange, piece.heard(at: 25)...piece.heard(at: 150))
        XCTAssertEqual(piece.heardRange, 18...108)
        XCTAssertEqual(piece.ownTempo("50"), .pace(69))
        XCTAssertEqual(piece.ownTempo("72"), .pace(100))
        XCTAssertEqual(piece.ownTempo("18"), .pace(25))
        XCTAssertEqual(piece.ownTempo("108"), .pace(150))
        XCTAssertEqual(piece.ownTempo("17"), .tooSlow(least: 18))
        XCTAssertEqual(piece.ownTempo("109"), .tooFast(most: 108))
        XCTAssertEqual(piece.ownTempo(""), OwnTempo.none)
        XCTAssertEqual(piece.ownTempo("0"), OwnTempo.none)
        // The field keeps digits alone, as many as a tempo has.
        XCTAssertEqual(OwnTempo.digits(of: "1 2a34"), "123")
        XCTAssertEqual(piece.ownTempo("9999"), .tooFast(most: 108))

        // In 6/8 the tempo is typed in dotted quarters: 30 of the piece's 60 is half its tempo.
        let compound = try XCTUnwrap(reading("""
            {"tempos": [{"at": 0, "microsecondsPerQuarter": 666667, "source": "notated"}],
             "tempo": {"perMinute": 90, "source": "notated", "beat": "dottedQuarter", "beatsPerMinute": 60,
                       "piece": {"perMinute": 90, "source": "notated", "beatsPerMinute": 60}, "player": null}}
            """))
        XCTAssertEqual(compound.heardRange, 15...90)
        XCTAssertEqual(compound.ownTempo("30"), .pace(50))
        XCTAssertEqual(compound.ownTempo("14"), .tooSlow(least: 15))
    }

    /// The slider of «Скорость» (B-65) sets the whole percent under the finger, held within its range.
    func testTheSliderSetsTheWholeValueUnderTheFingerWithinItsRange() {
        let range = TempoReading.percentRange
        XCTAssertEqual(PolkaSlider.value(at: 0, in: range), 25)
        XCTAssertEqual(PolkaSlider.value(at: 1, in: range), 150)
        XCTAssertEqual(PolkaSlider.value(at: 0.36, in: range), 70)
        XCTAssertEqual(PolkaSlider.value(at: 0.01, in: range), 26)
        XCTAssertEqual(PolkaSlider.value(at: -3, in: range), 25)
        XCTAssertEqual(PolkaSlider.value(at: 7, in: range), 150)
        XCTAssertEqual(PolkaSlider.part(of: 70, in: range), 0.36, accuracy: 0.0001)
        XCTAssertEqual(PolkaSlider.part(of: 400, in: range), 1)
    }
}
