import XCTest
@testable import MotiffLab

/// The window «Падающие ноты» (PolkaFallingWindow, PolkaHandsRhythm, PolkaPlaceRepeat): what it shows with a place and
/// with none, where its closing leads, the place's repeat in it and the page keys.
@MainActor
final class PolkaFallingWindowTests: XCTestCase {
    private func opened() async throws -> (kit: OpenedKitSession, window: PolkaFallingWindow) {
        let kit = try await OpenedKitSession.open()
        kit.session.score.shown = true
        return (kit, kit.session.tools.window)
    }

    private func until(_ holds: () -> Bool) async {
        for _ in 0..<100 where !holds() { try? await Task.sleep(for: .milliseconds(20)) }
    }

    /// With no place chosen the notes fall once through the whole piece and nothing repeats; a place chosen, that alone.
    func testItOpensWithNoPlaceAndFollowsTheOneChosen() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        let player = kit.session.player, second = PhrasePlace(unit: kit.units[1])
        XCTAssertNil(window.shown)
        window.present()
        XCTAssertEqual(window.shown, .falling, "the notes falling, the first time")
        XCTAssertNil(window.place)
        XCTAssertFalse(window.repeats)
        XCTAssertEqual(player.barBeats.whole?.upperBound, player.barBeats.bars.last?.end)
        kit.session.phrases.choose(second)
        await until { window.place == second.span && player.cycle }
        XCTAssertEqual(window.place, second.span)
        XCTAssertTrue(window.repeats)
        XCTAssertTrue(player.cycle, "its place repeats")
    }

    /// Closed and opened again, it comes back in the view it was left in.
    func testItComesBackInTheViewItWasLeftIn() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        window.present()
        window.show(.hands)
        XCTAssertEqual(window.shown, .hands)
        window.close()
        XCTAssertNil(window.shown)
        XCTAssertFalse(window.handsInferred)
        window.present()
        XCTAssertEqual(window.shown, .hands)
    }

    /// Opened from the PDF its × leads back there; taken away for the notes to show something, it leads nowhere.
    func testItsClosingLeadsBackToWhatItWasOpenedFrom() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        var back = 0
        window.present { back += 1 }
        XCTAssertNil(window.behind, "the notes were not seen under it")
        window.close()
        XCTAssertEqual(back, 1)
        window.present { back += 1 }
        window.leave()
        XCTAssertEqual(back, 1)
        window.present()
        window.close()
        XCTAssertEqual(back, 1, "the former way back is forgotten")
    }

    /// VoiceOver's step on the lanes moves the sound as a tap there does: with no place anywhere in the piece, in a place
    /// inside it.
    func testTheStepOnTheLanesMovesTheSoundWithAPlaceAndWithNone() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        let bars = session.player.barBeats.bars
        window.present()
        session.moveSoundInWindow(by: 1)
        await until { abs(session.player.tick - bars[1].start) < 1 }
        XCTAssertEqual(session.player.tick, bars[1].start, accuracy: 1)
        session.phrases.choose(second)
        await until { window.place == second.span && abs(session.player.tick - second.span.lowerBound) < 1 }
        session.moveSoundInWindow(by: -1)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(session.player.tick, second.span.lowerBound, accuracy: 1, "no farther than the place")
    }

    /// The row over the lanes names the hands that play: both, or the one chosen on the shelf.
    func testTheHandsThatPlayAreTheOnesChosen() {
        let both = HandsHeld(right: true, left: true)
        XCTAssertEqual(PolkaFallingWindow.playing(.both, of: both), [.left, .right])
        XCTAssertEqual(PolkaFallingWindow.playing(.left, of: both), [.left])
        XCTAssertEqual(PolkaFallingWindow.playing(.right, of: both), [.right])
        XCTAssertEqual(PolkaFallingWindow.playing(.left, of: HandsHeld(right: true)), [.right], "a choice that cannot be heard")
        XCTAssertEqual(PolkaFallingWindow.playing(.both, of: HandsHeld()), [])
    }

    /// A recording or the PDF over the notes closes it, and the page keys turn the pages again.
    func testWhatCoversTheNotesClosesIt() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        let focus = kit.session.score.focusModel
        XCTAssertNil(focus.placeKeys)
        window.present()
        XCTAssertNotNil(focus.placeKeys, "in the window they go from place to place")
        kit.session.coverNotes(.recording)
        XCTAssertFalse(window.open)
        XCTAssertNil(focus.placeKeys)
    }

    /// With no place the hands' rhythm is of the bars from the cursor's on, as many as a place may hold, to the piece's end.
    func testTheRhythmWithoutAPlaceIsOfTheBarsFromTheCursor() async throws {
        let (kit, _) = try await opened()
        defer { kit.close() }
        let beats = kit.session.player.barBeats
        let first = try XCTUnwrap(beats.bars.first), last = try XCTUnwrap(beats.bars.last)
        let most = min(first.number + ScoreSelection.mostBars - 1, last.number)
        XCTAssertEqual(PolkaHandsRhythm.stretch(from: 0, beats: beats), beats.span(bars: first.number...most))
        XCTAssertEqual(PolkaHandsRhythm.stretch(from: last.end - 1, beats: beats), beats.span(bars: last.number...last.number))
        XCTAssertNil(PolkaHandsRhythm.stretch(from: 0, beats: BarBeats()), "before the beats are read")
    }

    /// In the window the place always repeats (brief 4.4.10): with «Повтор» off it goes on as the window opens, goes on
    /// again when it is turned off there, and is off again as the window closes; a repeat that was on is left alone.
    func testThePlaceOfTheWindowRepeatsWhateverRepeatWas() {
        var off = PolkaHeldRepeat()
        XCTAssertFalse(off.toggles(holds: false, cycle: false), "outside the window «Повтор» is the musician's")
        XCTAssertTrue(off.toggles(holds: true, cycle: false), "«Повтор» off: on as the window opens")
        XCTAssertEqual(off.before, false)
        XCTAssertFalse(off.toggles(holds: true, cycle: true), "on now: nothing more")
        XCTAssertTrue(off.toggles(holds: true, cycle: false), "turned off there: on again")
        XCTAssertEqual(off.before, false, "what it was before the window is kept")
        XCTAssertTrue(off.toggles(holds: false, cycle: true), "the window closed: off again, as the musician had it")
        XCTAssertNil(off.before)
        XCTAssertFalse(off.toggles(holds: false, cycle: false))

        var on = PolkaHeldRepeat()
        XCTAssertFalse(on.toggles(holds: true, cycle: true))
        XCTAssertFalse(on.toggles(holds: false, cycle: true), "it was on: it stays on")
    }

    /// The page keys and pedals (behavior.md, 4.2.3): in the window they go from place to place however the pages turn;
    /// outside it they turn the page in «По страницам» and are not the notes' in «Лентой».
    func testThePedalGoesFromPlaceToPlaceInTheWindow() {
        XCTAssertEqual(PageKeyUse.of(turnsPages: true, places: true), .place)
        XCTAssertEqual(PageKeyUse.of(turnsPages: false, places: true), .place)
        XCTAssertEqual(PageKeyUse.of(turnsPages: true, places: false), .turn)
        XCTAssertNil(PageKeyUse.of(turnsPages: false, places: false))
    }
}
