import XCTest

@testable import MotiffLab

/// The tempo played (kit of 29.12, «Темп»; #1419, #1420): a share of the piece's tempo kept exactly, 0.1 to 1.25, said as a
/// whole number of the beats the meter counts (brief 4.4.5) and stepped by a metronome's marks; and the piece's own tempo,
/// apart from it.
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

    /// A setting over a piece of ♪ = 144 (♩ = 72 in 3/8), or over `reading`.
    private func setting(_ reading: TempoReading? = nil) throws -> TempoSetting {
        let tempo = TempoSetting()
        tempo.reading = try reading ?? self.tempo(countTicks: 240)
        return tempo
    }

    func testTheTempoIsHeldWithinItsLimitsAndTellsTheEngineOnlyWhenItChanged() {
        let tempo = TempoSetting()
        var sent: [Double] = []
        tempo.changed = { sent.append($0) }

        tempo.share = 97.0 / 144
        tempo.share = 4
        tempo.share = 1.25
        tempo.share = 0.03

        XCTAssertEqual(tempo.share, 0.1)
        XCTAssertEqual(sent, [97.0 / 144, 1.25, 0.1], "the share is exact, never a whole percent")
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
        XCTAssertEqual(try tempo(countTicks: 240).heardText(at: 0.7), "♪ = 101")
        XCTAssertEqual(try tempo(countTicks: 240).heardText(at: 0.75), "♪ = 108")
        XCTAssertEqual(try tempo(perMinute: 90, countTicks: 720).heardText(at: 0.5), "♩. = 30")
        XCTAssertEqual(try tempo(perMinute: 144, countTicks: 960).heardText(at: 0.5), "𝅗𝅥 = 36")
        XCTAssertEqual(try tempo("inferred").heardText(at: 0.5), "♩ ≈ 36")
        XCTAssertEqual(try tempo(countTicks: 361).countedText, "♩ = 72", "a beat no note is: quarters")
    }

    // MARK: - The steps (kit of 29.12, `behavior.speed-step`)

    /// ♪ = 101 goes up to 104 and down to 100, then from mark to mark.
    func testMinusAndPlusGoByAMetronomesMarks() throws {
        let tempo = try setting()
        func marks(from share: Double, up: Bool, _ count: Int) -> [Int?] {
            tempo.share = share
            return (0..<count).map { _ in
                tempo.share = tempo.stepped(up: up)
                return tempo.reading?.heard(at: tempo.share)
            }
        }
        XCTAssertEqual(marks(from: 0.7, up: true, 8), [104, 108, 112, 116, 120, 126, 132, 138])
        XCTAssertEqual(marks(from: 0.7, up: false, 12), [100, 96, 92, 88, 84, 80, 76, 72, 69, 66, 63, 60])
        XCTAssertEqual(marks(from: 138.0 / 144, up: true, 6), [144, 152, 160, 168, 176, 180], "the fastest is 1.25×, no mark")
        XCTAssertEqual(tempo.share, 1.25)
        XCTAssertEqual(tempo.stepped(up: true), 1.25)
        XCTAssertEqual(marks(from: 18.0 / 144, up: false, 3), [16, 14, 14])
        XCTAssertEqual(tempo.share, 0.1)
        XCTAssertEqual(marks(from: 0.1, up: true, 2), [16, 18])
    }

    /// Every band of the marks, from both of its sides.
    func testTheMarksOfEveryBand() {
        func walk(_ from: Int, up: Bool, _ count: Int) -> [Int] {
            (0..<count).reduce(into: [from]) { marks, _ in marks.append(MetronomeMarks.next(from: marks[marks.count - 1], up: up)) }
        }
        XCTAssertEqual(walk(36, up: true, 4), [36, 38, 40, 42, 44])
        XCTAssertEqual(walk(58, up: true, 6), [58, 60, 63, 66, 69, 72, 76])
        XCTAssertEqual(walk(116, up: true, 6), [116, 120, 126, 132, 138, 144, 152])
        XCTAssertEqual(walk(200, up: true, 3), [200, 208, 216, 224])
        XCTAssertEqual(walk(216, up: false, 9), [216, 208, 200, 192, 184, 176, 168, 160, 152, 144])
        XCTAssertEqual(walk(144, up: false, 5), [144, 138, 132, 126, 120, 116])
        XCTAssertEqual(walk(76, up: false, 6), [76, 72, 69, 66, 63, 60, 58])
        for beats in 1...300 {
            XCTAssertGreaterThan(MetronomeMarks.next(from: beats, up: true), beats)
            XCTAssertLessThan(MetronomeMarks.next(from: beats, up: false), beats)
        }
    }

    /// The window's −1 and +1: every whole number of beats can be set, and the piece's own is its whole tempo exactly.
    func testABeatMoreOrLessSetsEveryWholeNumberOfBeats() throws {
        let tempo = try setting()
        let reading = try XCTUnwrap(tempo.reading)
        tempo.share = 0.1
        var beats = [reading.heard(at: tempo.share)]
        while tempo.share < 1.25 {
            tempo.share = tempo.moved(up: true)
            beats.append(reading.heard(at: tempo.share))
            if beats.last == 144 { XCTAssertEqual(tempo.share, 1) }
        }
        XCTAssertEqual(beats, Array(14...180))
        while tempo.share > 0.1 { tempo.share = tempo.moved(up: false) }
        XCTAssertEqual(tempo.share, 0.1)

        // 81 quarters are 40.5 halves, said as 41: the piece's own number is still its own tempo.
        let halves = try setting(self.tempo(perMinute: 81, countTicks: 960))
        XCTAssertEqual(halves.reading?.countedText, "𝅗𝅥 = 41")
        halves.share = halves.moved(up: false)
        XCTAssertEqual(halves.reading?.heard(at: halves.share), 40)
        halves.share = halves.moved(up: true)
        XCTAssertEqual(halves.share, 1)
    }

    /// Along the slider a finger sets a whole number of beats, and a limit exactly at its end.
    func testTheSliderSetsAWholeNumberOfBeats() throws {
        let tempo = try setting()
        XCTAssertEqual(tempo.rounded(0.7), 101.0 / 144)
        XCTAssertEqual(tempo.rounded(0.999), 1)
        XCTAssertEqual(tempo.rounded(0), 0.1)
        XCTAssertEqual(tempo.rounded(2), 1.25)
    }

    /// A recording's own clock counts no beats: the tempo goes by shares.
    func testAnUnknownTempoGoesByShares() throws {
        let tempo = try setting(self.tempo("assumed"))
        tempo.share = 0.72
        XCTAssertEqual(tempo.stepped(up: true), 0.75)
        XCTAssertEqual(tempo.stepped(up: false), 0.7)
        XCTAssertEqual(tempo.moved(up: true), 0.73)
        XCTAssertEqual(tempo.rounded(0.7234), 0.72)
        tempo.share = 0.75
        XCTAssertEqual(tempo.stepped(up: true), 0.8)
        XCTAssertEqual(tempo.stepped(up: false), 0.7)
        let words = PolkaTempoWords(UIText(language: "ru"), tempo.reading)
        XCTAssertEqual(words.number(0.7), "0.7×")
        XCTAssertNil(words.share(0.7), "the number is the share")
        XCTAssertEqual(words.spoken(0.7), "0.7 от темпа пьесы")
    }

    // MARK: - Its words

    func testAShareIsWrittenToHundredthsWithADot() {
        XCTAssertEqual([0.7, 1, 1.25, 97.0 / 144, 0.1, 0.999, 1.05, 0.25].map(TempoShare.text), ["0.7", "1.0", "1.25", "0.67", "0.1", "1.0", "1.05", "0.25"])
    }

    func testTheTempoInWordsIsItsNumberAndItsShare() throws {
        let words = PolkaTempoWords(UIText(language: "ru"), try tempo(countTicks: 240))
        XCTAssertEqual(words.number(0.7), "♪ = 101")
        XCTAssertEqual(words.share(0.7), "(0.7×)")
        XCTAssertEqual(words.end(0.1), "14 (0.1×)")
        XCTAssertEqual(words.end(1.25), "180 (1.25×)")
        XCTAssertEqual(words.said(0.7), SaidWords(shown: "♪ = 101 (0.7×)", spoken: "восьмая 101 в минуту, 0.7 от темпа пьесы"))
        XCTAssertEqual(words.spokenPreset(0.25), "0.25 от темпа пьесы, восьмая 36")
        XCTAssertEqual(PolkaBehavior.tempoPresets.map(words.beats), ["36", "72", "108", "144", "180"])
        let english = PolkaTempoWords(UIText(language: "en"), try tempo(countTicks: 240)).said(0.7)
        XCTAssertEqual(english.shown, "♪ = 101 (0.7×)")
        XCTAssertFalse(english.spoken.contains("polkaPiece"), english.spoken)
    }

    /// Under «Ускорять по кругу» (IN-23): the round it is on, of how many, and the tempo that comes next.
    func testTheRampSaysItsRoundAndTheTempoThatComesNext() throws {
        let words = PolkaTempoWords(UIText(language: "ru"), try tempo(countTicks: 240))
        var run = TempoRamp.Run(ramp: TempoRamp(), passage: 0..<960, laps: 2)
        XCTAssertEqual(run.pace, 0.75)
        XCTAssertEqual(PolkaTempoRamp.line(run, words), SaidWords(shown: "круг 3 из 14, дальше ♪ = 115", spoken: "круг 3 из 14, дальше восьмая 115 в минуту"))
        run.laps = 11
        XCTAssertEqual(PolkaTempoRamp.line(run, words).shown, "круг 12 из 14, дальше ♪ = 144")
        run.laps = 12
        XCTAssertEqual(run.pace, 1)
        XCTAssertNil(run.next, "it holds its target")
        XCTAssertEqual(PolkaTempoRamp.line(run, words).shown, "круг 13, темп больше не растёт")
        XCTAssertEqual(PolkaTempoRamp.line(nil, words).shown, "каждые несколько кругов чуть быстрее")
    }

    // MARK: - The piece's own tempo (IN-22)

    func testThePiecesTempoSaysWhereItComesFrom() throws {
        func from(_ reading: TempoReading, edited: Int? = nil) -> String {
            String(PolkaPieceOwnTempo.sourceKey(reading, edited: edited).split(separator: ".").last ?? "")
        }
        XCTAssertEqual(from(try tempo()), "fromNotes")
        XCTAssertEqual(from(try tempo(from: "\"pdf\"")), "fromPdf")
        XCTAssertEqual(from(try tempo(from: "\"scan\"")), "fromNotes", "a scan's notes are read by a server")
        XCTAssertEqual(from(try tempo("default", perMinute: 80, from: "\"pdf\"")), "byDefault")
        XCTAssertEqual(from(try tempo("inferred")), "inferred")
        XCTAssertEqual(from(try tempo("player", player: "72")), "fromPlayer")
        XCTAssertEqual(from(try tempo(), edited: 70), "fromPlayer", "at once, before the notes are read with it")
        XCTAssertEqual(from(try tempo(), edited: 72), "fromNotes", "put back")
        for language in ["ru", "en"] {
            for key in ["fromNotes", "fromPdf", "byDefault", "inferred", "fromPlayer"] {
                let text = UIText(language: language)["polkaPiece.pieceTempo.\(key)"]
                XCTAssertFalse(text.contains("polkaPiece"), text)
            }
        }
    }

    /// It goes by a beat of the meter; music-core keeps whole quarters, so in 3/8 by the two eighths a quarter is.
    func testThePiecesTempoStepsByABeatWithinWhatMusicCoreTakes() throws {
        let eighths = try tempo(countTicks: 240)
        XCTAssertEqual(eighths.pieceStep(from: 72, up: false), 71)
        XCTAssertEqual(eighths.beats(quarters: 71), 142)
        XCTAssertEqual(try tempo().pieceStep(from: 72, up: true), 73)
        let halves = try tempo(countTicks: 960)
        XCTAssertEqual(halves.pieceStep(from: 72, up: true).map(halves.beats), 37)
        XCTAssertEqual(halves.pieceStep(from: 72, up: false).map(halves.beats), 35)
        XCTAssertNil(try tempo().pieceStep(from: 20, up: false))
        XCTAssertNil(try tempo().pieceStep(from: 300, up: true))
    }

    /// Corrected, the share stays and the tempo heard follows: 0.7 of ♪ = 120 is 84.
    func testThePiecesTempoCorrectedKeepsTheShare() throws {
        let tempo = try setting()
        tempo.share = 0.7
        tempo.reading = try self.tempo("player", perMinute: 60, countTicks: 240, player: "60")
        XCTAssertEqual(tempo.share, 0.7)
        XCTAssertEqual(tempo.reading?.heardText(at: tempo.share), "♪ = 84")
    }

    /// The number asked is shown at once; music-core is told once the finger rests, and «вернуть» tells it at once.
    func testThePiecesTempoIsToldOnceTheFingerRests() async throws {
        let reading = try tempo(countTicks: 240)
        var told: [Int?] = []
        var answers = true
        let edit = PolkaPieceTempoEdit { told.append($0); return answers }
        edit.step(reading, up: false)
        edit.step(reading, up: false)
        XCTAssertEqual(edit.asked, 70)
        XCTAssertEqual(told, [])
        await until { !told.isEmpty }
        XCTAssertEqual(told, [70], "once for both steps")
        edit.arrived(try tempo("player", perMinute: 70, countTicks: 240, player: "70"))
        XCTAssertNil(edit.asked)

        edit.putBack(reading)
        await until { told.count == 2 }
        XCTAssertEqual(told, [70, nil], "the piece's own is none of the musician's")

        answers = false
        edit.step(reading, up: true)
        edit.flush()
        await until { edit.asked == nil }
        XCTAssertEqual(told.count, 3)
        XCTAssertNil(edit.asked, "refused, the piece's number is back")
    }

    // MARK: - Kept (KeptTempo)

    /// The file keeps a whole percent, the exact share stays on this iPad while the file says the same.
    func testTheExactShareComesBackWhileThePiecesFileSaysTheSamePercent() throws {
        let name = "TempoTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        KeptTempo.keep(97.0 / 144, piece: "a", in: defaults)
        XCTAssertEqual(TempoShare.filePercent(97.0 / 144), 67)
        XCTAssertEqual(KeptTempo.share(filePercent: 67, piece: "a", in: defaults), 97.0 / 144)
        XCTAssertEqual(KeptTempo.share(filePercent: 80, piece: "a", in: defaults), 0.8, "changed on another iPad")
        XCTAssertEqual(KeptTempo.share(filePercent: 67, piece: "b", in: defaults), 0.67)
        XCTAssertEqual(KeptTempo.share(filePercent: 150, piece: "b", in: defaults), 1.25, "a speed of an older build over the limit")
        KeptTempo.keep(0.1, piece: "a", in: defaults)
        XCTAssertEqual(TempoShare.filePercent(0.1), 25, "the least a piece's file takes")
        XCTAssertEqual(KeptTempo.share(filePercent: 25, piece: "a", in: defaults), 0.1)
    }

    // MARK: - The slider and the ladder drawn

    /// The slider goes evenly over the tempo's range, and near the piece's own tempo stands on it.
    func testTheTempoSliderStandsOnThePiecesOwnTempo() {
        let range = TempoShare.range
        let whole = PolkaTempoSlider.part(of: 1, in: range)
        XCTAssertEqual(whole, 0.9 / 1.15, accuracy: 1e-9)
        func value(_ x: CGFloat) -> Double { PolkaTempoSlider.value(at: x, of: 400, in: range, whole: 1) }
        XCTAssertEqual(value(0), 0.1, accuracy: 1e-9)
        XCTAssertEqual(value(400), 1.25, accuracy: 1e-9)
        XCTAssertEqual(value(-30), 0.1, accuracy: 1e-9)
        for beside in [-1, 0, 1] as [CGFloat] { XCTAssertEqual(value(whole * 400 + beside * PolkaTempoMeasure.snap / 2), 1) }
        XCTAssertGreaterThan(value(whole * 400 + 2 * PolkaTempoMeasure.snap), 1)
    }

    /// The words over the line stand in its middle, and at an end of the slider within it.
    func testTheWordsOverTheSlidersLineStayWithinIt() {
        XCTAssertEqual(PolkaAlong.start(of: 100, in: 400, part: 0.5, inset: 12), 150)
        XCTAssertEqual(PolkaAlong.start(of: 100, in: 400, part: 1, inset: 12), 300)
        XCTAssertEqual(PolkaAlong.start(of: 100, in: 400, part: 0, inset: 12), 0)
        XCTAssertEqual(PolkaAlong.start(of: 100, in: 80, part: 0.5, inset: 12), 0)
    }

    /// The first column is the lowest, the last the full height, and none leaves the ladder or meets the next.
    func testTheLaddersColumnsRiseFromTheStartToTheTarget() {
        let size = CGSize(width: 400, height: PolkaTempoMeasure.ladderHigh)
        for count in [1, 2, 7, 116] {
            let columns = (0..<count).map { PolkaTempoLadder.column($0, of: count, in: size) }
            XCTAssertEqual(columns.last?.height, PolkaTempoMeasure.ladderHigh)
            if count > 1 { XCTAssertEqual(columns[0].height, PolkaTempoMeasure.ladderLow) }
            XCTAssertGreaterThanOrEqual(columns[0].minX, 0)
            XCTAssertLessThanOrEqual(columns[count - 1].maxX, size.width)
            for (one, next) in zip(columns, columns.dropFirst()) {
                XCTAssertLessThan(one.maxX, next.minX)
                XCTAssertLessThan(one.height, next.height)
                XCTAssertGreaterThan(one.width, 0)
            }
        }
    }

    // MARK: - A recording's speed, in percent

    /// A recording's speed (canvas R-05): its slider, 25 to 150 % by 5 %, sets the value of
    /// its grid nearest the finger, held within its range; with no step it takes every whole value.
    func testTheSliderSetsTheValueOfItsGridUnderTheFingerWithinItsRange() {
        let range = RecordingSpeed.range
        let step = PolkaTempoMeasure.recordingStep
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
        let step = PolkaTempoMeasure.recordingStep
        XCTAssertEqual(range.stepped(from: 63, by: step, up: true), 65)
        XCTAssertEqual(range.stepped(from: 65, by: step, up: true), 70)
        XCTAssertEqual(range.stepped(from: 65, by: step, up: false), 63, "down to the limit itself")
        XCTAssertEqual(range.stepped(from: 63, by: step, up: false), 63)
        XCTAssertEqual(PolkaSlider.value(at: 0, in: range, step: step), 63)
        XCTAssertEqual(PolkaSlider.value(at: 0.04, in: range, step: step), 65, "66.48 is nearer 65 than 70")
        XCTAssertEqual(PolkaSlider.value(at: 0.5, in: range, step: step), 105, "106.5 is nearer 105")
        XCTAssertEqual(PolkaSlider.value(at: 1, in: range, step: step), 150)
        let ticks = PolkaSlider.ticks(in: range, step: step, marks: RecordingSpeed.sliderMarks)
        XCTAssertEqual(ticks.first?.value, 65)
        XCTAssertTrue(ticks.allSatisfy { $0.value % step == 0 })
        XCTAssertEqual(ticks.filter(\.long).map(\.value), [75, 100, 125, 150])
    }

    /// Kit rules, «Скорость (и у нот, и у записи)»: − and + go by 5 %, to the next value of 5 in their direction, and stop
    /// at 25 and 150; a value between (a tempo typed, the ramp's step, an older file) stays until a step moves it.
    func testAStepOfTheSpeedGoesToTheNextFivePercentInItsDirectionWithinTheRange() {
        let range = RecordingSpeed.range
        let step = PolkaTempoMeasure.recordingStep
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
        let ticks = PolkaSlider.ticks(in: RecordingSpeed.range, step: PolkaTempoMeasure.recordingStep, marks: RecordingSpeed.sliderMarks)
        XCTAssertEqual(ticks.count, 26)
        XCTAssertEqual(ticks.first?.value, 25)
        XCTAssertEqual(ticks.last?.value, 150)
        XCTAssertEqual(ticks.filter(\.long).map(\.value), [25, 50, 75, 100, 125, 150])
        XCTAssertGreaterThanOrEqual(PolkaSize.sliderHeight, PolkaSize.touchMin, "the thumb's touch is the row's, 44 at least")
    }
}
