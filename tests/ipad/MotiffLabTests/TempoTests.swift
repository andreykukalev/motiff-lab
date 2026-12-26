import XCTest

@testable import MotiffLab

/// The pill's tempo (version 0.5.4, #511 section 17; version 0.5.5, #521 section 12): the piece tempo, one source of truth,
/// apart from the playback pace (25 % to 150 %, stepped by hand by 5 %), which changes only the speed heard; both in the
/// beat the meter counts (brief 4.4.5).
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

    /// A playback answer whose tempo is `perMinute` quarters, counted in beats of `countTicks`.
    private func tempo(_ source: String = "notated", perMinute: Int = 72, countTicks: Int = 480, player: String = "null", from: String = "null") throws -> TempoReading {
        try XCTUnwrap(reading("""
            {"tempos": [{"at": 0, "microsecondsPerQuarter": \(60_000_000 / perMinute), "source": "\(source)"}],
             "tempo": {"perMinute": \(perMinute), "source": "\(source)", "countTicks": \(countTicks),
                       "piece": {"perMinute": \(perMinute), "source": "\(source)", "from": \(from)}, "player": \(player)}}
            """))
    }

    /// Brief 4.4.5, 4.4.8: a tempo is said in the beat of the meter, an eighth in 3/8, a dotted quarter in 6/8, a half in 2/2.
    func testATempoIsSaidInTheBeatTheMeterCounts() throws {
        XCTAssertEqual(try tempo().countedText, "♩ = 72")
        XCTAssertEqual(try tempo(countTicks: 240).countedText, "♪ = 144")
        XCTAssertEqual(try tempo(countTicks: 240).heardText(at: 70), "♪ = 101")
        XCTAssertEqual(try tempo(countTicks: 240).heardText(at: 75), "♪ = 108")
        XCTAssertEqual(try tempo(perMinute: 90, countTicks: 720).heardText(at: 50), "♩. = 30")
        XCTAssertEqual(try tempo(perMinute: 144, countTicks: 960).heardText(at: 50), "𝅗𝅥 = 36")
        XCTAssertEqual(try tempo("inferred").heardText(at: 50), "♩ ≈ 36")
        XCTAssertEqual(try tempo(countTicks: 361).countedText, "♩ = 72", "a beat no note is: quarters")
    }

    /// «Изменить» (B-65) takes the piece's tempo in the note it is written in, which music-core keeps in whole quarters.
    func testThePiecesTempoIsTypedInItsWrittenNoteAndKeptInQuarters() throws {
        let compound = try tempo(perMinute: 90, countTicks: 720)
        XCTAssertEqual(compound.quarterNotes(61), 92, "♩. = 61")
        XCTAssertEqual(compound.setRange, 13...200)
        XCTAssertEqual(try tempo(countTicks: 240).printed, .quarter, "3/8 is typed in quarters: half of one is not kept")
        XCTAssertEqual(try tempo(countTicks: 240).setRange, 20...300)
        let cut = try tempo(countTicks: 960)
        XCTAssertEqual(cut.quarterNotes(36), 72)
        XCTAssertEqual(cut.setRange, 10...150)

        let russian = UIText(language: "ru")
        XCTAssertEqual(PolkaTempoDialog.pieceReach(cut, russian), "Сколько половинных в минуту у пьесы при скорости 100 %. Можно от 10 до 150.")
        XCTAssertEqual(PolkaTempoDialog.piece("36", cut, russian).value, 72)
        XCTAssertNil(PolkaTempoDialog.piece("9", cut, russian).value)
        XCTAssertEqual(PolkaTempoDialog.piece("9", cut, russian).said, "меньше 10: слишком медленно")
        XCTAssertEqual(PolkaTempoDialog.piece("151", cut, russian).said, "больше 150: слишком быстро")
        XCTAssertNil(PolkaTempoDialog.piece("", cut, russian).value)
        XCTAssertEqual(PolkaTempoDialog.ownReach(try tempo(countTicks: 240), russian),
                       "Сколько восьмых в минуту играть. Скорость меняется от 25 до 150 % темпа пьесы: здесь это от 36 до 216.")
    }

    /// Brief 4.4.5, the owner's answer 2 of 7.22: a tempo of one's own is typed in the piece's beat, is taken as its
    /// percent of the piece's tempo within 25 to 150 %, and outside it is not taken, with the bound it passed.
    func testATempoOfOnesOwnIsItsPercentWithinThePacesRangeAndOutsideItSaysTheBoundPassed() throws {
        let piece = try tempo()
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
        let compound = try tempo(perMinute: 90, countTicks: 720)
        XCTAssertEqual(compound.heardRange, 15...90)
        XCTAssertEqual(compound.ownTempo("30"), .pace(50))
        XCTAssertEqual(compound.ownTempo("14"), .tooSlow(least: 15))
        // In 3/8 in eighths, in 2/2 in halves (Andrei, 23.12, replaces the quarters of 17.12).
        XCTAssertEqual(try tempo(countTicks: 240).ownTempo("72"), .pace(50))
        XCTAssertEqual(try tempo(perMinute: 80, countTicks: 960).ownTempo("40"), .pace(100))
    }

    /// The piece's tempo in the speed's popover (B-65; Andrei, 18.12, answer 2): the beat the meter counts and its number,
    /// then the notes' own mark in 3/8, else where the tempo comes from.
    func testThePiecesTempoIsOneLineInTheNoteTheMeterCounts() throws {
        func line(_ reading: TempoReading, _ language: String = "ru") -> String {
            let line = PolkaPieceSpeed.pieceLine(reading, text: UIText(language: language))
            return line.tempo + " · " + line.from
        }
        XCTAssertEqual(line(try tempo(countTicks: 240)), "Темп пьесы: ♪ = 144 · в нотах ♩ = 72")
        XCTAssertEqual(line(try tempo()), "Темп пьесы: ♩ = 72 · из нот")
        XCTAssertEqual(line(try tempo(from: "\"pdf\"")), "Темп пьесы: ♩ = 72 · из PDF")
        XCTAssertEqual(line(try tempo(from: "\"scan\"")), "Темп пьесы: ♩ = 72 · из нот", "a scan's notes are read by a server")
        XCTAssertEqual(line(try tempo("default", perMinute: 80, from: "\"pdf\"")), "Темп пьесы: ♩ = 80 · в нотах не указан")
        XCTAssertEqual(line(try tempo(perMinute: 90, countTicks: 720)), "Темп пьесы: ♩. = 60 · из нот")
        XCTAssertEqual(line(try tempo(perMinute: 144, countTicks: 960)), "Темп пьесы: 𝅗𝅥 = 72 · из нот")
        XCTAssertEqual(line(try tempo("player", countTicks: 240, player: "72")), "Темп пьесы: ♪ = 144 · ваш")
        XCTAssertEqual(line(try tempo("inferred")), "Темп пьесы: ♩ ≈ 72 · по записи")
        XCTAssertEqual(line(try tempo("default", perMinute: 80)), "Темп пьесы: ♩ = 80 · в нотах не указан")
        XCTAssertEqual(line(try tempo("player", player: "72"), "en"), "Piece tempo: ♩ = 72 · yours")
        XCTAssertEqual(PolkaPieceSpeed.spokenPieceLine(try tempo(countTicks: 240), text: UIText(language: "ru")),
                       "Темп пьесы: 144 восьмых в минуту, из нот", "VoiceOver reads no note signs")
    }

    /// Under «Ускорять по кругу» (B-65): the round it is on and the one it gets faster after.
    func testTheRampSaysItsRoundAndWhenItGetsFaster() {
        let russian = UIText(language: "ru")
        var run = TempoRamp.Run(ramp: TempoRamp(), passage: 0..<960, laps: 2)
        XCTAssertEqual(run.pace, 75)
        XCTAssertEqual(PolkaPieceSpeed.rampLine(run, text: russian), "сейчас круг 3, быстрее после 4-го")
        run.laps = 11
        XCTAssertEqual(PolkaPieceSpeed.rampLine(run, text: russian), "сейчас круг 12, быстрее после 12-го")
        run.laps = 12
        XCTAssertEqual(run.pace, 100)
        XCTAssertNil(run.nextStep, "it holds its target")
        XCTAssertEqual(PolkaPieceSpeed.rampLine(run, text: russian), "сейчас круг 13, скорость больше не растёт")
        XCTAssertEqual(PolkaPieceSpeed.rampLine(nil, text: russian), "Включает повтор места")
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
