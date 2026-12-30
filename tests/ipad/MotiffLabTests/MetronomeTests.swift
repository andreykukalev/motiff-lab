import XCTest

@testable import MotiffLab

/// The metronome's rules (#521 section 15): it follows the piece tempo until the player gives it one of its own, what is
/// kept for a piece on the device says which of the two it is and its click pattern (brief 4.4.8), and where a pattern
/// clicks is music-core's: the app keeps the choice and sounds the answer.
final class MetronomeTests: XCTestCase {
    func testAClickPatternIsKeptAfterTheTempoAndAValueKeptBeforeItClicksEveryBeat() {
        XCTAssertEqual(MetronomeTempo.kept("-,3")?.pattern, ClickPattern(), "kept before the pattern: every beat")
        let pattern = ClickPattern(what: .thirds, silence: true, clickBars: 4, silentBars: 1)
        XCTAssertEqual(MetronomeTempo.keptText(own: 96, beats: 4, pattern: pattern), "96,4,thirds,4,1,1")
        XCTAssertEqual(MetronomeTempo.kept("96,4,thirds,4,1,1")?.pattern, pattern)
        XCTAssertEqual(MetronomeTempo.kept("-,2,first,2,2,0")?.pattern, ClickPattern(what: .first))
        XCTAssertEqual(MetronomeTempo.keptText(own: nil, beats: 2, pattern: ClickPattern()), "-,2", "every beat is kept as before")
        XCTAssertNil(MetronomeTempo.kept("96,4,fifths,2,2,0"), "a pattern music-core has no name for")
        XCTAssertNil(MetronomeTempo.kept("96,4,beat,0,2,1"), "no bars of clicks")
        XCTAssertNil(MetronomeTempo.kept("96,4,beat,2,17,1"), "more bars than a pattern takes")
        XCTAssertNil(MetronomeTempo.kept("96,4,beat,2,2"))
    }

    func testAPatternAsksMusicCoreForItsBarsOfSilenceOnlyWhileTheyAreOn() {
        let off = ClickPattern(what: .between, clickBars: 3, silentBars: 5).fields(beats: 4)
        XCTAssertEqual(off["what"] as? String, "between")
        XCTAssertEqual(off["beats"] as? Int, 4)
        XCTAssertNil(off["clickBars"])
        XCTAssertNil(off["silentBars"])
        let on = ClickPattern(silence: true, clickBars: 3, silentBars: 5).fields()
        XCTAssertEqual(on["what"] as? String, "beat")
        XCTAssertEqual(on["clickBars"] as? Int, 3)
        XCTAssertEqual(on["silentBars"] as? Int, 5)
        XCTAssertNil(on["beats"])
    }

    func testBarsClickInTurnAndAClickSoundsByItsLevel() {
        XCTAssertEqual((0..<6).map { ClickCycle.sounds([true, true, false], bar: $0) }, [true, true, false, true, true, false])
        XCTAssertTrue(ClickCycle.sounds([true, false], bar: -1), "before the first full bar: as that bar")
        XCTAssertTrue(ClickCycle.sounds([], bar: 3), "no turn answered: every bar clicks")
        XCTAssertNil(ClickSound.tone(ClickLevel.silent.rawValue))
        XCTAssertNil(ClickSound.tone(9), "not one of music-core's levels")
        let first = ClickSound.tone(ClickLevel.first.rawValue), beat = ClickSound.tone(ClickLevel.beat.rawValue)
        let part = ClickSound.tone(ClickLevel.part.rawValue)
        XCTAssertGreaterThan(first?.frequency ?? 0, beat?.frequency ?? 0, "the bar's first beat is higher")
        XCTAssertGreaterThan(beat?.gain ?? 0, part?.gain ?? 0, "a part of a beat is quieter")
        XCTAssertGreaterThan(part?.gain ?? 0, 0)
    }

    func testAnAnswerThatIsNotOneForOneIsCutToWhatItsListsShare() {
        let track = ClickTrack(at: [0, 480, 960], levels: [3, 2], starts: [true, false, false])
        XCTAssertEqual(track.at, [0, 480])
        XCTAssertEqual(track.starts, [true, false])
        XCTAssertEqual(track.cycle, [true])
    }

    func testWhatIsKeptForAPieceSaysWhetherTheMetronomeFollowsThePieceTempo() {
        XCTAssertNil(MetronomeTempo.kept("-,3")?.own)
        XCTAssertEqual(MetronomeTempo.kept("-,3")?.beats, 3)
        XCTAssertEqual(MetronomeTempo.kept("100,5")?.own, 100)
        XCTAssertEqual(MetronomeTempo.kept("100,5")?.beats, 5, "a bar of 5/4")
        XCTAssertEqual(MetronomeTempo.kept("100,13")?.beats, 4, "beats no bar has are four")
        XCTAssertEqual(MetronomeTempo.kept("500,4")?.own, 240)
        XCTAssertNil(MetronomeTempo.kept("x,4"))
        XCTAssertNil(MetronomeTempo.kept(nil))
        XCTAssertEqual(MetronomeTempo.keptText(own: nil, beats: 2), "-,2")
        XCTAssertEqual(MetronomeTempo.keptText(own: 96, beats: 4), "96,4")
    }

    /// Brief 4.4.8, kit rules «Доля метронома есть доля размера»: ♩ = 72 in 3/8 at 70 % is «♪ = 101».
    @MainActor
    func testTheMetronomeCountsTheMetersBeatAtTheSpeedHeardUntilThePlayerGivesItATempo() throws {
        let name = "motiff-metronome-follow-test"
        let store = try XCTUnwrap(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        defer { store.removePersistentDomain(forName: name) }

        let metronome = Metronome(store: store)
        metronome.load(piece: "p", tempo: 144, note: .eighth, beats: 3)
        XCTAssertEqual(metronome.bpm, 144)
        XCTAssertNil(metronome.own)
        XCTAssertEqual(metronome.beats, 3, "the first bar's beats")
        XCTAssertEqual(metronome.note, .eighth)
        metronome.pace(0.7)
        XCTAssertEqual(metronome.bpm, 101, "it follows the speed")

        metronome.change(bpm: 120)
        XCTAssertEqual(metronome.own, 120)
        metronome.pace(0.8)
        XCTAssertEqual(metronome.bpm, 120, "the player's own tempo stays when the speed changes")
        metronome.load(piece: "p", tempo: 150)
        XCTAssertEqual(metronome.bpm, 120, "and when the piece tempo does")

        metronome.change(bpm: 121)
        metronome.change(bpm: 120)
        XCTAssertNil(metronome.own, "set back to the tempo heard, 0.8 of 150, it follows the notes again")
        XCTAssertEqual(store.string(forKey: "motiff.pdf.metronome.p"), "-,3")
        metronome.pace(1)
        XCTAssertEqual(metronome.bpm, 150)

        metronome.change(pattern: ClickPattern(what: .halves))
        XCTAssertEqual(store.string(forKey: "motiff.pdf.metronome.p"), "-,3,halves,2,2,0", "the pattern is kept with the piece")

        metronome.load(piece: "p")
        XCTAssertEqual(metronome.bpm, 150, "the same piece keeps its tempo")
        XCTAssertEqual(metronome.pattern.what, .halves)
        metronome.pace(0.7)
        metronome.load(piece: "q")
        XCTAssertEqual(metronome.bpm, 80, "another piece with no tempo is at the default, whatever the speed of the one before")
        XCTAssertEqual(metronome.beats, 4)
        XCTAssertEqual(metronome.note, .quarter)
        XCTAssertEqual(metronome.pattern, ClickPattern(), "and clicks every beat until its musician says otherwise")
    }

    /// Issue #1334: while the notes play the clicks go with them, so the tempo shown is theirs.
    @MainActor
    func testWhileTheNotesPlayTheTempoIsTheirsAndThePlayersOwnComesBackAfter() throws {
        let store = try XCTUnwrap(UserDefaults(suiteName: "metronome-playing"))
        store.removePersistentDomain(forName: "metronome-playing")
        defer { store.removePersistentDomain(forName: "metronome-playing") }
        let metronome = Metronome(store: store)
        metronome.load(piece: "p", tempo: 100, note: .quarter, beats: 4)
        metronome.pace(0.7)
        metronome.change(bpm: 80)
        metronome.lock(true)
        XCTAssertEqual(metronome.bpm, 70, "the notes' tempo")
        metronome.pace(0.9)
        XCTAssertEqual(metronome.bpm, 90, "and their new speed")
        metronome.faster()
        XCTAssertEqual(metronome.bpm, 90, "«Без музыки» set meanwhile leaves the music's tempo")
        XCTAssertEqual(metronome.byItself, 81, "a take, which stops the notes, clicks at the player's own")
        metronome.lock(false)
        XCTAssertEqual(metronome.bpm, 81, "and it is heard once they stop")
        metronome.followNotes()
        XCTAssertNil(metronome.own)
        XCTAssertEqual(metronome.bpm, 90, "«Темп пьесы»")
        XCTAssertEqual(store.string(forKey: "motiff.pdf.metronome.p"), "-,4")
    }

    /// Kit rules, «Отсчёт» and «Точки долей»: both choices are every piece's, and mark the clicks the engine sounds.
    @MainActor
    func testWhenAndHowItClicksAreKeptForEveryPiece() throws {
        let store = try XCTUnwrap(UserDefaults(suiteName: "metronome-choices"))
        store.removePersistentDomain(forName: "metronome-choices")
        defer { store.removePersistentDomain(forName: "metronome-choices") }
        let metronome = Metronome(store: store), track = ClickTrack(at: [0], levels: [3], starts: [true])
        XCTAssertEqual(metronome.choices.when, .both)
        XCTAssertEqual(metronome.choices.sense, .both)
        XCTAssertEqual(metronome.choices.marked(track), track)
        XCTAssertFalse(metronome.counts, "a metronome that is off counts nothing")
        metronome.choices.when = .count
        metronome.choices.sense = .seen
        XCTAssertTrue(metronome.choices.marked(track).fades)
        XCTAssertFalse(metronome.choices.marked(track).heard)
        let again = Metronome(store: store)
        XCTAssertEqual(again.choices.when, .count)
        XCTAssertEqual(again.choices.sense, .seen)
        XCTAssertEqual(ClickWhen.allCases.filter(\.counts), [.both, .count])
    }

    /// PD-12: a PDF has no metre of its own, so its count is the musician's, kept for the piece with its tempo.
    @MainActor
    func testTheCountOfAPieceWithoutNotesIsKept() throws {
        let store = try XCTUnwrap(UserDefaults(suiteName: "metronome-count"))
        store.removePersistentDomain(forName: "metronome-count")
        let metronome = Metronome(store: store)
        metronome.load(piece: "pdf")
        metronome.change(beats: 3)
        metronome.change(bpm: 96)
        metronome.edit { $0.what = .first }
        XCTAssertEqual(metronome.pattern, ClickPattern(what: .first))
        metronome.change(beats: 13)
        XCTAssertEqual(metronome.beats, 3, "a count no bar has")
        metronome.load(piece: "other")
        XCTAssertEqual(metronome.beats, 4)
        metronome.load(piece: "pdf")
        XCTAssertEqual(metronome.beats, 3)
        XCTAssertEqual(metronome.bpm, 96)
    }
}
