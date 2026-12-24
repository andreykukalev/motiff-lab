import XCTest

@testable import MotiffLab

/// The engine's click with the notes (brief 4.4.8): it sounds the places music-core answered for the metronome's click
/// pattern (`ClickTrack`), each by its level, in the bars that click.
extension PlaybackEngineTests {
    func off_testTheMetronomeClicksThePlacesMusicCoreAnswered() {
        let e = engine(samples: false)
        e.handle(.metronome(ClickTrack(at: [0, 480, 960, 1440, 1920], levels: [3, 2, 2, 2, 3], starts: [true, false, false, false, true])))
        e.handle(.play)

        let out = e.render(frames: frames(Double(quarter * 4 + 1000)))

        // A click is a sine starting at phase 0, so it is first heard one frame after its beat.
        XCTAssertEqual(onsets(out), [1, quarter + 1, quarter * 2 + 1, quarter * 3 + 1, quarter * 4 + 1])
    }

    func off_testAPartOfABeatClicksAndASilentPlaceDoesNot() {
        let e = engine(samples: false)
        e.handle(.metronome(ClickTrack(at: [0, 240, 480, 720], levels: [3, 1, 0, 1], starts: [true, false, false, false])))
        e.handle(.play)

        XCTAssertEqual(onsets(e.render(frames: frames(Double(quarter * 2)))), [1, quarter / 2 + 1, quarter * 3 / 2 + 1])
    }

    func off_testBarsOfSilenceFollowBarsOfClicksAndWhatComesBeforeTheFirstBarClicks() {
        // A pickup of a beat, then bars of two beats; a bar of clicks, then a bar of silence.
        let e = engine(samples: false)
        e.handle(.metronome(ClickTrack(at: [0, 480, 960, 1440, 1920, 2400], levels: [2, 3, 2, 3, 2, 3],
                                       starts: [false, true, false, true, false, true], cycle: [true, false])))
        e.handle(.play)

        let out = e.render(frames: frames(Double(quarter * 5 + 1000)))

        XCTAssertEqual(onsets(out), [1, quarter + 1, quarter * 2 + 1, quarter * 5 + 1], "the pickup and bar 1 click, bar 2 is silent, bar 3 clicks")
    }

    func off_testTheBarsOfSilenceGoOnCountingAsAPlaceRepeats() {
        // One bar on repeat, a click on its first beat, every second bar silent: every second time round is silent.
        let e = engine(samples: false)
        e.handle(.metronome(ClickTrack(at: [0, 1920, 3840], levels: [3, 3, 3], starts: [true, true, true], cycle: [true, false])))
        e.handle(.loop(start: 0, end: 1920))
        e.handle(.play)

        let out = e.render(frames: frames(Double(quarter * 12 + 1000)))

        XCTAssertEqual(onsets(out), [1, quarter * 8 + 1])
    }
}
