import XCTest
@testable import MotiffLab

/// The panel «Падающие ноты» (PolkaFallingWindow, PolkaHandsRhythm): what it shows with a place and
/// with none, where its closing leads, «Повтор» in it and the page keys.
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
        XCTAssertEqual(player.barBeats.whole?.upperBound, player.barBeats.bars.last?.end)
        kit.session.phrases.choose(second)
        await until { window.place == second.span && player.cycle }
        XCTAssertEqual(window.place, second.span)
        XCTAssertTrue(player.cycle, "its place repeats")
    }

    /// Each opening begins with the falling notes, whatever it was left in, unless the rhythm is asked for.
    func testEachOpeningBeginsWithTheFallingNotes() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        window.present()
        window.show(.hands)
        XCTAssertEqual(window.shown, .hands)
        window.close()
        XCTAssertNil(window.shown)
        XCTAssertFalse(window.handsInferred)
        window.present()
        XCTAssertEqual(window.shown, .falling)
        window.close()
        window.show(.hands)
        XCTAssertEqual(window.shown, .hands)
    }

    /// Opened from the PDF its × leads back there; taken away for the notes to show something, it leads nowhere.
    func testItsClosingLeadsBackToWhatItWasOpenedFrom() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        var back = 0
        window.present { back += 1 }
        window.close()
        XCTAssertEqual(back, 1)
        window.present { back += 1 }
        window.leave()
        XCTAssertEqual(back, 1)
        window.present()
        window.close()
        XCTAssertEqual(back, 1, "the former way back is forgotten")
    }

    /// It is seen once the notes' page has told how high it stands, and not if it was closed meanwhile.
    func testItIsSeenOnceItsHeightIsKnown() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        window.present(at: 480)
        XCTAssertNil(window.seen)
        await until { window.seen != nil }
        XCTAssertEqual(window.seen, .falling)
        window.close()
        XCTAssertNil(window.seen)
        window.present(at: 960)
        window.close()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertNil(window.seen)
    }

    /// A panel at the side and the falling notes are never there together: the one opened last is seen, the other closes.
    func testThePanelOpenedLastIsTheOneSeen() {
        XCTAssertTrue(PolkaFootOrPanel.seesFoot(true, panel: true, stood: false), "opened over a panel")
        XCTAssertFalse(PolkaFootOrPanel.seesFoot(true, panel: true, stood: true), "a panel opened beside them")
        XCTAssertTrue(PolkaFootOrPanel.seesFoot(true, panel: false, stood: true))
        XCTAssertFalse(PolkaFootOrPanel.seesFoot(false, panel: false, stood: true))
    }

    /// The pencil taken closes the falling notes, whose place its panel takes, and they put the pencil away (E-large-11, E-large-28).
    func testThePencilAndTheFallingNotesAreNeverTogether() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        let pencil = PolkaPencil(kit.session)
        window.present()
        pencil.take(.boundary)
        XCTAssertFalse(window.open)
        XCTAssertEqual(pencil.tool, .boundary)
        window.present()
        XCTAssertTrue(window.open)
        XCTAssertNil(pencil.tool)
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

    /// With no place the hands' rhythm is of the bars round the cursor, as many as a place may hold, and read again before the strip comes to their end.
    func testTheRhythmWithoutAPlaceIsOfTheBarsRoundTheCursor() async throws {
        let (kit, _) = try await opened()
        defer { kit.close() }
        let beats = kit.session.player.barBeats
        let first = try XCTUnwrap(beats.bars.first), last = try XCTUnwrap(beats.bars.last)
        let most = ScoreSelection.mostBars
        XCTAssertEqual(PolkaHandsRhythm.stretch(round: 0, beats: beats), beats.span(bars: first.number...min(last.number, first.number + most * 3 / 4 - 1)))
        XCTAssertEqual(PolkaHandsRhythm.stretch(round: last.end - 1, beats: beats), beats.span(bars: max(first.number, last.number - most / 4)...last.number))
        XCTAssertNil(PolkaHandsRhythm.stretch(round: 0, beats: BarBeats()), "before the beats are read")
        let inner = try XCTUnwrap(beats.span(bars: first.number + 2...first.number + 3))
        XCTAssertEqual(PolkaHandsRhythm.stretch(of: inner, beats: beats), first.start..<inner.upperBound, "a place with the bars that lead into it")
        XCTAssertEqual(PolkaHandsRhythm.stretch(of: inner, beats: BarBeats()), inner)
        let start = try XCTUnwrap(PolkaHandsRhythm.stretch(round: 0, beats: beats))
        XCTAssertTrue(PolkaHandsRhythm.reaches(start, round: 0, beats: beats))
        XCTAssertEqual(PolkaHandsRhythm.reaches(start, round: start.upperBound - 1, beats: beats), start.upperBound == last.end)
    }

    /// «Повтор» is the musician's in the window too (Andrei, 2026-12-30): off, the place still holds the sound, which plays it once
    /// and does not go on past it; closed, the sound goes on through the piece as on the notes (E-large-9).
    func testWithRepeatOffThePlaceSoundsOnceInTheWindow() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        session.phrases.choose(second)
        await until { window.place == second.span && session.player.cycle }
        session.toggleRepeat()
        XCTAssertNil(PlaybackModel.held(session.player.model), "on the notes the piece goes on")
        window.present()
        XCTAssertFalse(session.player.cycle, "the window turns nothing on")
        XCTAssertEqual(PlaybackModel.loopStep(session.player.model), .once(second.span))
        XCTAssertNil(session.player.loop, "nothing goes round")
        session.toggleRepeat()
        XCTAssertEqual(PlaybackModel.loopStep(session.player.model), .loop(second.span))
        session.toggleRepeat()
        await until { abs(session.player.tick - second.span.lowerBound) < 1 }
        session.moveSoundInWindow(by: -1)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(session.player.tick, second.span.lowerBound, accuracy: 1, "no farther than the place")
        window.close()
        XCTAssertEqual(PlaybackModel.loopStep(session.player.model), .loopOff)
    }

    /// The place played once, the lanes stand at its end though the cursor is back at the start, until the sound plays or
    /// the cursor is put elsewhere.
    func testTheLanesStandAtThePlacesEndTillTheSoundGoesOn() {
        XCTAssertTrue(PolkaLanesModel.stands(atEndWith: 1900, playing: false, last: 1900, start: 960), "as the sound stops")
        XCTAssertTrue(PolkaLanesModel.stands(atEndWith: 960, playing: false, last: 1900, start: 960), "the cursor back at the start")
        XCTAssertFalse(PolkaLanesModel.stands(atEndWith: 960, playing: true, last: 960, start: 960), "Play again")
        XCTAssertFalse(PolkaLanesModel.stands(atEndWith: 1440, playing: false, last: 960, start: 960), "put elsewhere")
    }

    /// The player's word that the sound ended puts the lanes at the place's end.
    func testTheSoundsEndPutsTheLanesAtThePlacesEnd() async throws {
        let (kit, window) = try await opened()
        defer { kit.close() }
        let (player, second) = (kit.session.player, PhrasePlace(unit: kit.units[1]))
        kit.session.phrases.choose(second)
        await until { window.place == second.span && player.cycle && abs(player.tick - second.span.lowerBound) < 1 }
        kit.session.toggleRepeat()
        window.present()
        player.ended.send()
        XCTAssertEqual(window.falling.roll.shown.position?.tick, second.span.upperBound)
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
