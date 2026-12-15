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
}
