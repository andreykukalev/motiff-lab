import XCTest

@testable import MotiffLab

/// The pill's tempo (version 0.5.4, #511 section 17; version 0.5.5, #521 section 12): the piece tempo, one source of truth,
/// apart from the playback pace (25 % to 150 %, stepped by hand by 5 %), which changes only the speed heard; dotted
/// quarters in 6/8.
@MainActor
final class TempoTests: XCTestCase {
    /// The tempo of a playback answer's "tempos", "tempo" and "bars", typed as `PlaybackAnswer` types them.
    private struct Tempos: Decodable {
        let tempos: [PlaybackAnswer.TempoChange]
        let tempo: PlaybackAnswer.StartTempo?
        let bars: [PlaybackAnswer.Bar]?
    }

    private func reading(_ json: String) -> TempoReading? {
        guard let answer = try? JSONDecoder().decode(Tempos.self, from: Data(json.utf8)) else { return nil }
        return TempoReading.read(answer.tempo, first: answer.tempos.first, bar: answer.bars?.first)
    }

    func testTheTempoIsHeldWithin25To150AndTellsTheEngineOnlyWhenItChanged() {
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
        XCTAssertEqual(TypedTempo.digits("1 2a34"), "123")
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
        XCTAssertNil(compound.halves("30"), "a dotted quarter's piece says no halves")
    }

    /// «Свой темп» in 2/2 and 3/2 (Andrei, 2026-12-17): the field takes quarters, and under it the typed tempo is said
    /// in the piece's half notes, a half rounded up; nothing before a number, nor where the beat is a quarter (3/8).
    func testInAMeterOfHalvesTheTypedQuartersAreSaidInHalves() throws {
        let tempo = """
            "tempos": [{"at": 0, "microsecondsPerQuarter": 750000, "source": "notated"}],
            "tempo": {"perMinute": 80, "source": "notated", "beat": "quarter", "beatsPerMinute": 80,
                      "piece": {"perMinute": 80, "source": "notated", "beatsPerMinute": 80}, "player": null}
            """
        let cut = try XCTUnwrap(reading("""
            {\(tempo), "bars": [{"number": 1, "onset": 0, "beatTicks": 960, "beatsPerBar": 2}]}
            """))
        XCTAssertTrue(cut.halfBeat)
        XCTAssertEqual(cut.ownTempo("80"), .pace(100), "the field still takes quarters")
        XCTAssertEqual(cut.halves("80"), 40)
        XCTAssertEqual(cut.halves("81"), 41)
        XCTAssertEqual(cut.halves("1"), 1)
        XCTAssertNil(cut.halves(""))
        XCTAssertNil(cut.halves("0"))
        let russian = UIText(language: "ru")
        XCTAssertEqual(russian.count("polkaPiece.own.halves", 40), "= 40 половинных")
        XCTAssertEqual(russian.count("polkaPiece.own.halves", 41), "= 41 половинная")
        XCTAssertEqual(russian.count("polkaPiece.own.halves", 42), "= 42 половинные")
        XCTAssertEqual(UIText(language: "en").count("polkaPiece.own.halves", 40), "= 40 half notes")
        XCTAssertEqual(UIText(language: "en").count("polkaPiece.own.halves", 1), "= 1 half note")

        let eighths = try XCTUnwrap(reading("""
            {\(tempo), "bars": [{"number": 1, "onset": 0, "beatTicks": 240, "beatsPerBar": 3}]}
            """))
        XCTAssertFalse(eighths.halfBeat)
        XCTAssertNil(eighths.halves("80"), "3/8 counts quarters, as Für Elise does")
        XCTAssertNil(try XCTUnwrap(reading("{\(tempo)}")).halves("80"), "no bars, no halves")
    }

    /// The piece's tempo in the speed's popover (Andrei, 18.12, answer 2): one line with the note the meter counts and the
    /// number in it, a half note in 2/2, a dotted quarter in 6/8, a quarter otherwise (3/8 too, as the app counts it),
    /// and where it comes from; none for the default of a piece without a tempo, nor while it is not known.
    func testThePiecesTempoIsOneLineInTheNoteTheMeterCounts() throws {
        let russian = UIText(language: "ru")
        func line(_ json: String) throws -> String? {
            PolkaPieceSpeed.pieceLine(try XCTUnwrap(reading(json)), text: russian)
        }
        func tempo(_ source: String, perMinute: Int = 72, beat: String = "quarter", beats: Int = 72, player: String = "null",
                   bars: String = "") -> String {
            """
            {"tempos": [{"at": 0, "microsecondsPerQuarter": \(60_000_000 / perMinute), "source": "\(source)"}],
             "tempo": {"perMinute": \(perMinute), "source": "\(source)", "beat": "\(beat)", "beatsPerMinute": \(beats),
                       "piece": {"perMinute": \(perMinute), "source": "\(source)", "beatsPerMinute": \(beats)},
                       "player": \(player)}\(bars)}
            """
        }
        XCTAssertEqual(try line(tempo("notated")), "Темп пьесы: ♩ = 72 · из нот")
        XCTAssertEqual(try line(tempo("notated", perMinute: 90, beat: "dottedQuarter", beats: 60)), "Темп пьесы: ♩. = 60 · из нот")
        let cut = #", "bars": [{"number": 1, "onset": 0, "beatTicks": 960, "beatsPerBar": 2}]"#
        XCTAssertEqual(try line(tempo("notated", perMinute: 144, beats: 144, bars: cut)), "Темп пьесы: 𝅗𝅥 = 72 · из нот",
                       "in 2/2 the number is in halves too")
        XCTAssertEqual(try line(tempo("notated", perMinute: 145, beats: 145, bars: cut)), "Темп пьесы: 𝅗𝅥 = 73 · из нот",
                       "a half rounded up, as «Свой темп» says it")
        XCTAssertEqual(try line(tempo("player", player: "72")), "Темп пьесы: ♩ = 72 · ваш")
        XCTAssertEqual(try line(tempo("inferred")), "Темп пьесы: ♩ ≈ 72 · по записи")
        XCTAssertNil(try line(tempo("default", perMinute: 80, beats: 80)), "a piece without a tempo says none")
        XCTAssertNil(try line(tempo("assumed")), "a recording's own clock is no tempo")
        XCTAssertEqual(PolkaPieceSpeed.pieceLine(try XCTUnwrap(reading(tempo("player", player: "72"))), text: UIText(language: "en")),
                       "Piece tempo: ♩ = 72 · yours")
        // The popover's heading, heard at the speed, counts in the same note (Andrei, 18.12, answer 2 of 10:30).
        XCTAssertEqual(try XCTUnwrap(reading(tempo("notated"))).countedHeardText(at: 50), "♩ = 36")
        XCTAssertEqual(try XCTUnwrap(reading(tempo("notated", perMinute: 90, beat: "dottedQuarter", beats: 60)))
            .countedHeardText(at: 50), "♩. = 30")
        XCTAssertEqual(try XCTUnwrap(reading(tempo("notated", perMinute: 144, beats: 144, bars: cut))).countedHeardText(at: 50),
                       "𝅗𝅥 = 36", "in 2/2 the heading is in halves too")
    }

    /// The speed's slider (canvas R-05; kit rules, «Скорость»: «ползунок 25–150 % шагами по 5 %») sets the value of
    /// its grid nearest the finger, held within its range; with no step it takes every whole value.
    func testTheSliderSetsTheValueOfItsGridUnderTheFingerWithinItsRange() {
        let range = TempoReading.percentRange
        let step = PolkaBehavior.speedStep
        XCTAssertEqual(PolkaSlider.value(at: 0, in: range, step: step), 25)
        XCTAssertEqual(PolkaSlider.value(at: 1, in: range, step: step), 150)
        XCTAssertEqual(PolkaSlider.value(at: 0.36, in: range, step: step), 70)
        XCTAssertEqual(PolkaSlider.value(at: 0.01, in: range, step: step), 25, "no step of 1 %")
        XCTAssertEqual(PolkaSlider.value(at: 0.03, in: range, step: step), 30)
        XCTAssertEqual(PolkaSlider.value(at: -3, in: range, step: step), 25)
        XCTAssertEqual(PolkaSlider.value(at: 7, in: range, step: step), 150)
        XCTAssertEqual(PolkaSlider.value(at: 0.01, in: range), 26)
        XCTAssertEqual(PolkaSlider.part(of: 70, in: range), 0.36, accuracy: 0.0001)
        XCTAssertEqual(PolkaSlider.part(of: 400, in: range), 1)
    }

    /// A recording's speed starts where music-core allows (`Limits.speeds`), which may be no multiple of 5: the grid stays
    /// on the multiples of 5 (anchored at 0), the range's ends stops too, so no step or slide lands on 68 % (E-speed-1).
    func testTheSpeedsGridStaysOnFivesFromALowerLimitOffIt() {
        let range = 63...150
        let step = PolkaBehavior.speedStep
        XCTAssertEqual(range.stepped(from: 63, by: step, up: true), 65)
        XCTAssertEqual(range.stepped(from: 65, by: step, up: true), 70)
        XCTAssertEqual(range.stepped(from: 65, by: step, up: false), 63, "down to the limit itself")
        XCTAssertEqual(range.stepped(from: 63, by: step, up: false), 63)
        XCTAssertEqual(PolkaSlider.value(at: 0, in: range, step: step), 63)
        XCTAssertEqual(PolkaSlider.value(at: 0.04, in: range, step: step), 65, "66.48 is nearer 65 than 70")
        XCTAssertEqual(PolkaSlider.value(at: 0.5, in: range, step: step), 105, "106.5 is nearer 105")
        XCTAssertEqual(PolkaSlider.value(at: 1, in: range, step: step), 150)
        let ticks = PolkaSlider.ticks(in: range, step: step, marks: TempoReading.sliderMarks)
        XCTAssertEqual(ticks.first?.value, 65)
        XCTAssertTrue(ticks.allSatisfy { $0.value % step == 0 })
        XCTAssertEqual(ticks.filter(\.long).map(\.value), [75, 100, 125, 150])
    }

    /// Kit rules, «Скорость (и у нот, и у записи)»: − and + go by 5 %, to the next value of 5 in their direction, and stop
    /// at 25 and 150; a value between (a tempo typed, the ramp's step, an older file) stays until a step moves it.
    func testAStepOfTheSpeedGoesToTheNextFivePercentInItsDirectionWithinTheRange() {
        let range = TempoReading.percentRange
        let step = PolkaBehavior.speedStep
        XCTAssertEqual(step, 5)
        XCTAssertEqual(range.stepped(from: 70, by: step, up: false), 65)
        XCTAssertEqual(range.stepped(from: 70, by: step, up: true), 75)
        XCTAssertEqual(range.stepped(from: 69, by: step, up: false), 65)
        XCTAssertEqual(range.stepped(from: 69, by: step, up: true), 70)
        XCTAssertEqual(range.stepped(from: 26, by: step, up: false), 25)
        XCTAssertEqual(range.stepped(from: 25, by: step, up: false), 25, "off at the slowest")
        XCTAssertEqual(range.stepped(from: 148, by: step, up: true), 150)
        XCTAssertEqual(range.stepped(from: 150, by: step, up: true), 150, "off at the fastest")
        XCTAssertEqual(range.stepped(from: 77, by: 1, up: true), 78, "a step of 1 for the steppers that have it")
    }

    /// The − or + held steps faster the longer it is held (kit rules, «Скорость»: «удержание шагает быстрее»; Andrei's
    /// answer 1 of 18.12, `behavior.repeat-…`): the first repeat after 400 ms, then every 150 ms, and past 1.5 s every
    /// 80 ms, not 60, so a finger can still let go on the value it wants.
    func testAHeldStepRepeatsAfterItsDelayAndFasterOnceHeldLong() {
        var times: [TimeInterval] = []
        var last: TimeInterval?
        while times.count < 40 {
            let next = PolkaHold.next(after: last)
            times.append(next)
            last = next
        }
        XCTAssertEqual(PolkaBehavior.repeatDelay, 0.4, accuracy: 0.0001)
        XCTAssertEqual(PolkaBehavior.repeatInterval, 0.15, accuracy: 0.0001)
        XCTAssertEqual(PolkaBehavior.repeatFastAfter, 1.5, accuracy: 0.0001)
        XCTAssertEqual(PolkaBehavior.repeatIntervalFast, 0.08, accuracy: 0.0001, "80 ms, Andrei's answer 1")
        XCTAssertEqual(times[0], PolkaBehavior.repeatDelay, accuracy: 0.0001)
        XCTAssertEqual(times[1] - times[0], PolkaBehavior.repeatInterval, accuracy: 0.0001)
        let gaps = zip(times.dropFirst(), times).map { $0 - $1 }
        let fast = times.firstIndex { $0 >= PolkaBehavior.repeatFastAfter }
        XCTAssertNotNil(fast)
        if let fast {
            XCTAssertTrue(gaps[..<fast].allSatisfy { abs($0 - PolkaBehavior.repeatInterval) < 0.0001 })
            XCTAssertTrue(gaps[fast...].allSatisfy { abs($0 - PolkaBehavior.repeatIntervalFast) < 0.0001 })
        }
    }

    /// E-speed-2: a tap steps once as it is lifted; a hold that has stepped takes no step more as it is let go.
    func testAHoldThatHasSteppedTakesNoStepMoreOnItsLift() {
        var press = PolkaHold.Press()
        press.begin()
        press.end()
        XCTAssertTrue(press.lifted(), "a tap steps once")

        press.begin()
        XCTAssertTrue(press.due())
        XCTAssertTrue(press.due())
        press.end()
        XCTAssertFalse(press.lifted(), "the lift of a hold is no step more")

        press.begin()
        press.end()
        XCTAssertTrue(press.lifted(), "the next tap steps again")
    }

    /// E-speed-2: a slide off ends the hold: no step of the schedule comes after it, and the next tap still steps.
    func testASlideOffEndsTheHoldAndLeavesTheNextTapItsStep() {
        var press = PolkaHold.Press()
        press.begin()
        XCTAssertTrue(press.due())
        press.end()
        XCTAssertFalse(press.holding)
        XCTAssertFalse(press.due(), "no step after the finger slid off")

        press.begin()
        press.end()
        XCTAssertTrue(press.lifted(), "a slide off's step does not eat the next tap")
    }

    /// The speed's slider draws R-05's ticks (`size.slider`): one every 5 % from 25 to 150, the long ones with their
    /// numbers at 25, 50, … 150.
    func testTheSlidersTicksStandEveryStepAndTheLongOnesEveryTwentyFive() {
        let ticks = PolkaSlider.ticks(in: TempoReading.percentRange, step: PolkaBehavior.speedStep, marks: TempoReading.sliderMarks)
        XCTAssertEqual(ticks.count, 26)
        XCTAssertEqual(ticks.first?.value, 25)
        XCTAssertEqual(ticks.last?.value, 150)
        XCTAssertEqual(ticks.filter(\.long).map(\.value), [25, 50, 75, 100, 125, 150])
        XCTAssertGreaterThanOrEqual(PolkaSize.sliderHeight, PolkaSize.touchMin, "the thumb's touch is the row's, 44 at least")
    }
}
