import XCTest

@testable import MotiffLab

/// Bars heard once in place of the piece at a press of a Play beside words about them (`PolkaHeardAlone`: an assistant's
/// answer, a rhythm's finding): what sounds, its passes, and the piece as it stood once they end (E-large-5).
@MainActor
final class PolkaHeardAloneTests: XCTestCase {
    private func note(_ onset: Double, _ pitch: Int = 60) -> PlaybackNote {
        PlaybackNote(onset: onset, duration: 240, pitch: pitch, velocity: 64)
    }

    /// Lets the tasks started by a press or by the player's change run.
    private func settle(until done: () -> Bool) async {
        for _ in 0..<1000 where !done() { await Task.yield() }
    }

    func testAPlaySoundsItsBarsAndStopsWhenPressedAgain() async {
        let player = Player()
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        heard.press("e1.0", over: 0..<960) { [self] in [[note(0), note(1920)]] }
        await settle { heard.sounding != nil }
        XCTAssertEqual(heard.sounding, "e1.0")
        XCTAssertTrue(player.hearingAlone)
        heard.press("e1.0", over: 0..<960) { XCTFail("not read again"); return [] }
        await settle { heard.sounding == nil }
        XCTAssertNil(heard.sounding)
        XCTAssertFalse(player.hearingAlone)
    }

    /// «Сыграть оба варианта»: the notes as written, then with the draft; another Play pressed meanwhile takes over.
    func testAComparisonSoundsItsTwoPassesOneAfterAnother() async {
        let player = Player()
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        heard.press("both", over: 0..<960) { [self] in [[note(0, 64)], [note(0, 62)]] }
        await settle { heard.sounding != nil }
        player.setLoop(nil) // The first pass ended, as the player says it at the loop's end.
        await settle { player.hearingAlone }
        XCTAssertTrue(player.hearingAlone, "the second follows")
        XCTAssertEqual(heard.sounding, "both")
        player.setLoop(nil)
        await settle { heard.sounding == nil }
        XCTAssertNil(heard.sounding, "and no third")
    }

    /// «Послушать все места подряд»: each place over its own bars, with the notes that begin in it.
    func testPlacesSoundOneAfterAnotherEachOverItsOwnBars() async {
        let player = Player()
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        let notes = [note(0), note(480), note(1920)]
        let passes = [PolkaHeardAlone<String>.Pass(0..<960, of: notes), PolkaHeardAlone<String>.Pass(1920..<2880, of: notes)]
        XCTAssertEqual(passes.map(\.notes.count), [2, 1])
        XCTAssertEqual(heard.pass, 0)
        heard.press("all") { passes }
        await settle { heard.sounding != nil }
        player.setLoop(nil)
        await settle { player.hearingAlone }
        XCTAssertTrue(player.hearingAlone, "the second place follows")
        XCTAssertEqual(heard.sounding, "all")
        XCTAssertEqual(heard.pass, 1)
        player.setLoop(nil)
        await settle { heard.sounding == nil }
        XCTAssertNil(heard.sounding)
    }

    /// The screen it is of goes as it is stopped: the piece's repeat comes back all the same.
    func testStoppedAndLetGoItStillPutsThePieceBack() async throws {
        let player = try await loaded()
        let place = try bar(6, player).lowerBound..<bar(7, player).upperBound
        player.apply(.select(place, .new))
        player.apply(.cycle)
        try await wait("the repeat") { player.loop == place }
        var heard: PolkaHeardAlone<String>? = PolkaHeardAlone(player: player)
        heard?.wire()
        heard?.press("one", over: 0..<960) { [self] in [[note(0)]] }
        try await wait("it sounds") { player.hearingAlone }
        heard?.stop()
        heard = nil
        try await wait("the repeat again") { player.loop == place }
    }

    /// What stands beside the button goes: the sound stops, and no pass follows.
    func testStoppedItGoesToNoOtherPass() async {
        let player = Player()
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        heard.press("both", over: 0..<960) { [self] in [[note(0, 64)], [note(0, 62)]] }
        await settle { heard.sounding != nil }
        heard.stop()
        await settle { heard.sounding == nil }
        XCTAssertNil(heard.sounding)
        XCTAssertFalse(player.hearingAlone)
    }

    func testAPlayWithNothingToHearOrGoneMeanwhileStartsNothing() async {
        let player = Player()
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        var read = false
        heard.press("empty", over: 0..<960) { [self] in read = true; return [[note(0)], [note(1920)]] }
        await settle { read }
        await settle { heard.sounding != nil }
        XCTAssertNil(heard.sounding, "one of the two has no notes there")
        read = false
        heard.press("gone", over: 0..<960) { [self] in read = true; return [[note(0)]] }
        heard.forget()
        await settle { read }
        await settle { heard.sounding != nil }
        XCTAssertNil(heard.sounding)
        XCTAssertFalse(player.hearingAlone)
    }

    /// «Падающие ноты» opened or closed meanwhile, «Повтор» off: they sound on, and the piece takes the window's rule at their end.
    func testTheFallingNotesOpenedMeanwhileLeaveThemSounding() async {
        let player = Player()
        player.hold(selection: 960..<1920)
        player.apply(.cycle)
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        heard.press("e1.0", over: 0..<960) { [self] in [[note(0)]] }
        await settle { player.hearingAlone }
        player.apply(.once(true))
        XCTAssertTrue(player.hearingAlone)
        XCTAssertNotNil(player.alone?.before, "how the piece stood is kept")
        XCTAssertEqual(PlaybackModel.loopStep(player.model), .once(960..<1920))
    }

    // MARK: - The cursor (E-large-5)

    /// The kit's piece with its sound loaded and the cursor at bar 9; the test's end shuts the player down.
    private func loaded() async throws -> Player {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        let player = Player()
        await player.load(piece: piece.id)
        addTeardownBlock { @MainActor in
            player.shutdown()
            _ = MusicCore.close(piece: piece.id)
        }
        let nine = try bar(9, player).lowerBound
        player.apply(.place(nine))
        try await wait("the cursor at bar 9") { abs(player.tick - nine) < 1 }
        return player
    }

    private func bar(_ number: Int, _ player: Player) throws -> Range<Double> {
        try XCTUnwrap(player.barBeats.span(bars: number...number), "the piece has bar \(number)")
    }

    private func wait(_ what: String, until done: () -> Bool) async throws {
        for _ in 0..<1000 where !done() { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(done(), what)
    }

    /// Presses the Play of `id` and waits until its bar is heard.
    private func hear(_ id: String, bar number: Int, _ heard: PolkaHeardAlone<String>, _ player: Player) async throws {
        let bars = try bar(number, player)
        heard.press(id, over: bars) { [self] in [[note(bars.lowerBound)]] }
        try await wait("bar \(number) sounds") { heard.sounding == id && player.state == .playing && bars.contains(player.tick) }
    }

    /// With no place chosen: stopped by its button, also after a second one took over, the cursor is back at bar 9.
    func testTheCursorGoesBackWhereItStood() async throws {
        let player = try await loaded()
        let stood = try bar(9, player).lowerBound
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        try await hear("a", bar: 2, heard, player)
        try await hear("b", bar: 4, heard, player)
        heard.press("b", over: 0..<1) { [] }
        try await wait("back at bar 9") { heard.sounding == nil && player.state == .stopped && abs(player.tick - stood) < 1 }
    }

    /// Heard through with «Повтор» off: Play plays the chosen place, not on from the bars heard.
    func testPlayStillPlaysThePlaceAfterwards() async throws {
        let player = try await loaded()
        let place = try bar(6, player).lowerBound..<bar(7, player).upperBound
        player.apply(.select(place, .new))
        player.apply(.cycle)
        try await wait("the cursor at the place") { abs(player.tick - place.lowerBound) < 1 }
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        try await hear("a", bar: 2, heard, player)
        let closed = PolkaPieceResume(piece: 0, project: nil, score: ScoreController(), player: player).now()
        XCTAssertEqual(closed.tick, place.lowerBound, accuracy: 1, "closed meanwhile, the piece opens again at the place")
        try await wait("heard through") { heard.sounding == nil && player.state == .stopped && abs(player.tick - place.lowerBound) < 1 }
        XCTAssertEqual(player.selection, place)
        XCTAssertFalse(player.cycle)
        player.apply(.press)
        try await wait("the place plays") { player.state == .playing && place.contains(player.tick) }
    }

    /// A tap in the notes before or after the bars heard ends them: the piece itself plays on from the tap at once, a
    /// comparison's second pass does not start, and stopped, the cursor stays there (brief 6.8.4, rule 5).
    func testATapMeanwhilePlaysThePieceOnFromThere() async throws {
        let player = try await loaded()
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        for tapped in [3, 10] {
            let bars = try bar(6, player)
            heard.press("both", over: bars) { [self] in [[note(bars.lowerBound, 64)], [note(bars.lowerBound, 62)]] }
            try await wait("bar 6 sounds") { heard.sounding == "both" && player.state == .playing && bars.contains(player.tick) }
            let at = try bar(tapped, player).lowerBound
            player.apply(.place(at))
            XCTAssertFalse(player.hearingAlone, "the piece's own notes sound")
            try await wait("bar \(tapped) plays") { heard.sounding == nil && player.state == .playing && player.tick > at && player.tick < at + 960 }
            player.apply(.press)
            try await wait("stopped") { player.state == .stopped }
            XCTAssertFalse(player.hearingAlone, "no second pass")
            XCTAssertTrue((at..<at + 1920).contains(player.tick), "at the tap, neither at bar 6 nor at bar 9: \(player.tick)")
        }
    }

    func testAPlaceChosenMeanwhileKeepsTheCursor() async throws {
        let player = try await loaded()
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        try await hear("a", bar: 2, heard, player)
        let place = try bar(5, player).lowerBound..<bar(6, player).upperBound
        player.apply(.select(place, .new))
        try await wait("its sound gave way") { heard.sounding == nil }
        if player.state != .stopped { player.apply(.press) }
        try await wait("stopped") { player.state == .stopped }
        XCTAssertTrue(place.contains(player.tick), "at the place chosen, not back at bar 9")
    }
}
