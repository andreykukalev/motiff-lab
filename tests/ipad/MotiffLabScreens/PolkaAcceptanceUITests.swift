import UIKit
import XCTest

/// Andrei's acceptance tests of milestone 04 (the issue is named at each), as far as the simulator can walk them and no
/// other journey does, on a Für Elise just opened: his steps by touch, what must happen by the probe and the screen. The
/// rest of them: the piece opened as it was left and the repeat with no place in PolkaOpeningUITests
/// (#1116, #1173), another piece and back in ScreensUITests (#1172), the falling notes in PolkaToolsUITests (#1119).
/// Pictures are those journeys' too. What only the ear, the Pencil or a real iPad tells stays Andrei's.
@MainActor
final class PolkaAcceptanceUITests: XCTestCase {
    private static let bars5to6 = 3120..<4560
    private static let bars5to8 = 3120..<5760

    /// #1116: stopped inside bars 5–8, the app closed as a musician closes it and opened again: the same piece, place and
    /// red line, silent, and Play goes on from the line.
    func testTheAppGoesOnFromWhereItStopped() throws {
        try WorkedPiece.untouched("stopped", of: self) { walk in
            try PieceControls(walk: walk).choose(5, 8, Self.bars5to8)
            // Slowly, so that neither stretch of the sound comes to the end of the round.
            try PieceControls(walk: walk).speed(.half)
            try walk.press(walk.button("Слушать место"), "Play of the place")
            try walk.until("a bar and more heard", timeout: 10) { $0.on("playing") && ($0.int("tick") ?? 0) > 3900 }
            let stopped = try pause(walk)
            XCTAssertTrue(Self.bars5to8.contains(stopped), "stopped inside the place: \(stopped)")

            try closeFromTheSwitcher(walk)
            walk.launch([])
            try walk.until("the same piece at once, its place and its line, silent", timeout: 40) { probe in
                probe.screen == "score" && probe.ready && probe.span("sel") == Self.bars5to8 && probe.on("loop")
                    && !probe.on("playing") && abs((probe.int("tick") ?? 0) - stopped) <= 1
            }
            XCTAssertEqual(walk.tempo().value as? String, PieceTempo.half.spoken, "the tempo it was left at")

            let play = try walk.need(walk.button("Слушать место"), "Play of the place", timeout: 20)
            try walk.see("the sound ready", timeout: 30) { play.isEnabled }
            try walk.press(play, "Play, the one touch")
            let first = try walk.until("the music again", timeout: 10) { $0.on("playing") }
            XCTAssertGreaterThanOrEqual(first.int("tick") ?? 0, stopped - 1, "from the red line, not from the place's start")
        }
    }

    /// #1170: a place round at 100 eighths a minute instead of 144, set by − along the metronome's marks, with nothing between its rounds; a touch of the notes moves the red line
    /// alone, and a page turned by the finger and back loses nothing.
    func testAPlaceSlowlyRoundAndRound() throws {
        try WorkedPiece.untouched("slowly", of: self) { walk in
            try PieceControls(walk: walk).choose(5, 6, Self.bars5to6)
            try walk.until("the repeat lit") { $0.on("loop") }
            for mark in [138, 132, 126, 120, 116, 112, 108, 104, 100] { try PieceControls(walk: walk).slower(to: mark) }
            try walk.press(walk.button("Слушать место"), "Play of the place")
            try Rounds(walk: walk, place: Self.bars5to6).unbroken(3, at: 100)
            let stopped = try pause(walk)

            @MainActor func kept(_ what: String) throws {
                try walk.until("\(what): the place kept, silent") { $0.ready && $0.span("sel") == Self.bars5to6 && !$0.on("playing") }
                XCTAssertEqual(walk.tempo().value as? String, PieceTempo(eighths: 100).spoken, what)
            }
            try WorkedPiece.spot(of: 10, at: 0.3, walk).tap()
            try walk.until("the red line at the note touched") { $0.int("tick") != stopped && $0.int("tick") == 6480 }
            try kept("after a touch of the notes")

            let notes = walk.element(id: "ml-notes"), map = walk.map
            let pages = map.value as? String
            notes.swipeLeft()
            try walk.see("the next pages") { map.value as? String != pages }
            try kept("on the next pages")
            notes.swipeRight()
            try walk.see("the first pages again") { map.value as? String == pages }
            try kept("back on the first pages")
        }
    }

    /// #1118, #1200: the three hands while the music plays: left, right, both, each by one touch, and nothing else changed.
    func testTheHandChangesWhileItPlays() throws {
        try WorkedPiece.untouched("hand", of: self) { walk in
            try PieceControls(walk: walk).choose(5, 8, Self.bars5to8)
            XCTAssertTrue(PieceControls(walk: walk).hand("both").isSelected)
            try walk.press(walk.button("Слушать место"), "Play of the place")
            for next in ["left", "right", "both"] {
                try walk.press(PieceControls(walk: walk).hand(next), "the hand «\(next)»")
                try walk.see("the hand «\(next)» chosen") { PieceControls(walk: walk).hand(next).isSelected }
                try walk.until("the music, the place and the repeat went on") {
                    $0.on("playing") && $0.on("loop") && $0.span("sel") == Self.bars5to8
                }
                XCTAssertEqual(walk.tempo().value as? String, PieceTempo.own.spoken, "the tempo as it was")
                XCTAssertFalse(walk.element(id: "ml-panel").exists || walk.element(id: "ml-place-panel").exists, "no panel")
            }
            try Rounds(walk: walk, place: Self.bars5to8).listen(1)
            try pause(walk)
        }
    }

    /// #1171: only the musician's edges: two set at barlines, the second dragged a bar further, both there after the app is
    /// closed, and from the first phrase to the second with one touch, the arrows by phrases, while the music plays.
    func testOnesOwnPhrases() throws {
        try WorkedPiece.untouched("own-phrases", of: self) { walk in
            let first = 0..<3120, second = 3120..<6480
            XCTAssertFalse(walk.button(beginning: "Фраза ").exists, "the app set no phrase by itself")
            try PieceControls(walk: walk).takePencil()
            XCTAssertTrue(walk.button("Граница фразы").isSelected, "the pencil's first tool, the phrases' boundary, is on")
            try WorkedPiece.spot(of: 4, at: 0.98, walk).tap()
            try walk.need(walk.said("Граница поставлена"), "«Граница поставлена»")
            try walk.need(walk.said("Граница фразы после такта 4"), "the line after bar 4")
            try WorkedPiece.spot(of: 8, at: 0.98, walk).tap()
            try walk.need(walk.said("Граница фразы после такта 8"), "the line after bar 8")
            try WorkedPiece.spot(of: 8, at: 1, walk).press(forDuration: 0.1, thenDragTo: WorkedPiece.spot(of: 9, at: 0.98, walk))
            try walk.need(walk.said("Граница фразы после такта 9"), "the line a bar further")
            XCTAssertFalse(walk.said("Граница фразы после такта 8").exists, "the line has moved, not doubled")
            try PieceControls(walk: walk).putPencilAway()

            let aside = try PieceControls(walk: walk).spokenAside(ofPhrase: 2)
            // Closed with no place chosen and nothing played since: the lines are kept by themselves.
            try closeFromTheSwitcher(walk)
            walk.launch(["-ml-screens-spoken"])
            try walk.until("the piece again", timeout: 40) { $0.screen == "score" && $0.ready }
            try WorkedPiece.soundReady(walk)
            // After a launch into the open piece VoiceOver's elements stood about 38 to the right of the notes (#1227).
            XCTAssertEqual(try PieceControls(walk: walk).spokenAside(ofPhrase: 2), aside, accuracy: 3, "VoiceOver's number where it was")

            try PieceControls(walk: walk).leaf(by: "phrases")
            try walk.press(PieceControls(walk: walk).number(ofPhrase: 1), "number 1 over the notes")
            try walk.until("the first phrase the place") { $0.span("sel") == first }
            try walk.press(walk.button("Слушать место"), "Play of the phrase")
            try walk.until("the first phrase sounds") { $0.on("playing") && first.contains($0.int("tick") ?? -1) }
            try walk.press(walk.button("Следующая фраза"), "«Следующая фраза» while it plays")
            try walk.until("the second phrase the place, and what sounds") {
                $0.on("playing") && $0.span("sel") == second && second.contains($0.int("tick") ?? -1)
            }
            try pause(walk)
            try onlyTwoPhrases(walk)
        }
    }

    /// #1115: a phrase from the upbeat to the second beat of bar 4 is exactly that, round and round, and «+1 после места»
    /// moves its end alone.
    func testAPhraseFromTheUpbeat() throws {
        try WorkedPiece.untouched("upbeat", of: self) { walk in
            let phrase = 0..<2880
            try PieceControls(walk: walk).takePencil()
            try WorkedPiece.spot(of: 4, at: 0.75, walk).tap()
            try walk.need(walk.said("Граница фразы после такта 4"), "the line before the note touched, inside bar 4")
            try PieceControls(walk: walk).putPencilAway()
            try walk.press(PieceControls(walk: walk).number(ofPhrase: 1), "number 1 over the notes")
            try walk.until("the place from the upbeat to the line") { $0.span("sel") == phrase }
            let block = walk.element(id: "ml-place")
            XCTAssertTrue(block.label.contains("затакта") && block.label.contains("долю 2"), "the place by bar and beat: \(block.label)")
            try walk.press(walk.button("Слушать место"), "Play of the phrase")
            try Rounds(walk: walk, place: phrase).unbroken(3)
            try pause(walk)

            try walk.press(block, "the place in the middle of the shelf")
            try walk.press(walk.button("+1 после места"), "«До 5.»")
            try walk.until("the end at bar 5's, the beginning where it was") { $0.span("sel") == 0..<3840 }
        }
    }

    /// #1117, IN-24, IN-26: without the metronome's count the music starts at once; with it, two bars of 3/8 are counted, 5 s at half the
    /// tempo, before the first round alone; a change of the tempo counts again, slower; Pause takes the count back; off again, at once.
    func testTwoBarsAreCountedOnceBeforeThePlace() throws {
        try WorkedPiece.untouched("count-in", of: self) { walk in
            let controls = PieceControls(walk: walk), half = PieceTempo.half.eighths, slower = 69
            try controls.choose(5, 6, Self.bars5to6)
            try controls.speed(.half)
            let rounds = Rounds(walk: walk, place: Self.bars5to6)
            let uncounted = try rounds.wait(after: play(walk), at: half)
            XCTAssertLessThan(uncounted, 1.25, "no count: at once")
            try pause(walk)

            try controls.countIn(on: true)
            try toTheFirstNote(walk)
            let counted = try rounds.wait(after: play(walk), at: half)
            XCTAssertGreaterThan(counted, 4, "two bars counted first")
            try rounds.unbroken(3, at: half)
            try pause(walk)

            try toTheFirstNote(walk)
            try play(walk)
            walk.tempo().coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
            let again = try rounds.wait(after: Date(), at: slower)
            XCTAssertGreaterThan(again, 4, "counted from the start again, at \(slower)")
            XCTAssertEqual(walk.tempo().value as? String, PieceTempo(eighths: slower).spoken)
            try pause(walk)

            try toTheFirstNote(walk)
            let line = try pauseInTheCount(walk)
            XCTAssertEqual(line, Self.bars5to6.lowerBound, "Pause in the count: nothing has sounded")

            try controls.countIn(on: false)
            let off = try rounds.wait(after: play(walk), at: slower)
            XCTAssertLessThan(off, 1.25, "at once again")
            try pause(walk)
        }
    }

    /// #1174, #1218: under the metronome, which clicks before the music starts, two rounds at 0.7 of the tempo, two at 0.8 and then
    /// the tempo the ramp's end was pulled to, where it stays; then the metronome turned off while the music goes on, and the ramp.
    func testFasterEveryTwoRounds() throws {
        try WorkedPiece.untouched("faster", of: self) { walk in
            try PieceControls(walk: walk).choose(5, 6, Self.bars5to6)
            let metronome = walk.element(id: "ml-metronome")
            try walk.press(metronome, "the metronome on the shelf")
            try walk.see("the metronome on") { metronome.isSelected }
            XCTAssertFalse(walk.element(id: "ml-metronome-panel").exists, "by one touch, no panel opened")
            try walk.until("the notes silent") { !$0.on("playing") }

            let ramp = walk.app.switches["Ускорять по кругу"]
            try walk.press(walk.tempo(), "the shelf's tempo")
            try walk.press(ramp, "«Ускорять по кругу»")
            let goal = try setRamp(walk)
            walk.outside()
            let begins = PieceTempo(eighths: 101).spoken + ", до " + goal.number
            try walk.see("«\(begins)» on the shelf") { walk.tempo().value as? String == begins }

            try walk.press(walk.button("Слушать место"), "Play of the place")
            var heard: [Int: Int] = [:]
            var reached = false
            try Rounds(walk: walk, place: Self.bars5to6).listen(8, at: 101) { round, through in
                if (0.2...0.7).contains(through) {
                    heard[round] = (walk.tempo().value as? String)?.split { !$0.isNumber }.first.flatMap { Int($0) }
                } else if round >= 5, !reached {
                    // The notice stays for 4 s from the start of the fifth round.
                    let notice = walk.said("Цель достигнута: темп ")
                    reached = notice.exists && notice.label.contains("\(goal.eighths)")
                }
            }
            XCTAssertTrue(reached, "«Цель достигнута», with \(goal.eighths)")
            XCTAssertEqual((1...8).map { heard[$0] ?? 0 }, [101, 101, 115, 115] + Array(repeating: goal.eighths, count: 4), "the tempo of each round")
            XCTAssertEqual(walk.tempo().value as? String, goal.spoken, "no «до» once it is there")

            try walk.press(metronome, "the metronome on the shelf")
            try walk.see("the metronome off") { !metronome.isSelected }
            try walk.until("the music goes on without the clicks") { $0.on("playing") && $0.span("sel") == Self.bars5to6 }
            try pause(walk)
            try walk.press(walk.tempo(), "the shelf's tempo")
            try walk.press(ramp, "«Ускорять по кругу» again")
            try walk.see("the ramp off") { ramp.value as? String == "0" }
            walk.outside()
            try walk.see("no «до» on the shelf") { (walk.tempo().value as? String)?.contains(", до ") == false }
        }
    }
}

// MARK: - The steps they share

private extension PolkaAcceptanceUITests {
    /// Play pressed; about when the finger came down (`Walk.press` waits half a second after it).
    @discardableResult
    func play(_ walk: Walk) throws -> Date {
        try walk.press(walk.button("Слушать место"), "Play of the place")
        return Date().addingTimeInterval(-0.5)
    }

    /// Pause pressed; where the red line then stands.
    @discardableResult
    func pause(_ walk: Walk) throws -> Int {
        try walk.press(walk.button("Пауза"), "Pause")
        return try whereItStopped(walk)
    }

    /// Play and, while the bars are counted before the music, Pause by a second touch of the same spot: no look for
    /// «Пауза», which takes 3.5 s of the count's 5. Where the red line then stands.
    func pauseInTheCount(_ walk: Walk) throws -> Int {
        let button = try walk.settled(walk.button("Слушать место"), "Play of the place").frame
        let middle = walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: button.midX, dy: button.midY))
        let line = walk.probe()?.int("tick")
        middle.tap()
        try walk.until("the count going, no note yet") { $0.on("playing") && $0.int("tick") == line }
        middle.tap()
        return try whereItStopped(walk)
    }

    private func whereItStopped(_ walk: Walk) throws -> Int {
        try walk.until("the sound paused") { !$0.on("playing") }
        // The player's last report of where it stopped may come after its state.
        walk.pause(0.3)
        return walk.probe()?.int("tick") ?? -1
    }

    /// The app closed as Andrei's test says: a finger up from the bottom edge, held until the switcher shows, and the
    /// app's card flicked up. It is ended still in the foreground, never told of the background (run 51426975186). The
    /// finger does not open the switcher each time (run 51451251850), so it is made again when the app still runs. The
    /// card is there without the switcher too, as large as the screen then: it is flicked only when it is smaller.
    func closeFromTheSwitcher(_ walk: Walk) throws {
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let edge = board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.999))
        let middle = board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
        let ours = NSPredicate(format: "identifier BEGINSWITH %@", "card:com.andreykukalev.motifflab:")
        let card = board.descendants(matching: .any).matching(ours).firstMatch
        for _ in 1...3 where walk.app.state != .notRunning {
            edge.press(forDuration: 0.05, thenDragTo: middle, withVelocity: .slow, thenHoldForDuration: 1.5)
            walk.pause(3)
            let shown = try walk.need(card, "the app's card in the switcher", timeout: 6).frame
            guard shown.width < board.frame.width else { continue }
            card.swipeUp(velocity: .fast)
            try? walk.see("the app closed") { walk.app.state == .notRunning }
            print("SCREEN-STATE after the flick of the card at \(shown): \(walk.app.state.rawValue) (1 closed, 3 background, 4 foreground)")
        }
        guard walk.app.state == .notRunning else { throw walk.miss("the app closed from the switcher") }
    }

    /// A tap on the first note of the chosen bars 5–6 itself, as Andrei's test says: at the very edge of the place, which
    /// a finger may also take hold of to move.
    func toTheFirstNote(_ walk: Walk) throws {
        try WorkedPiece.spot(of: 5, at: 0.12, walk).tap()
        try walk.until("the red line at the place's first note") { $0.int("tick") == Self.bars5to6.lowerBound }
    }

    /// The piece leafed to its end by the finger: the two phrases on the first pages, no other anywhere.
    func onlyTwoPhrases(_ walk: Walk) throws {
        let map = walk.map
        try walk.need(PieceControls(walk: walk).number(ofPhrase: 1), "the first phrase's number")
        try walk.need(PieceControls(walk: walk).number(ofPhrase: 2), "the second phrase's number")
        for _ in 1...6 {
            XCTAssertFalse(walk.button(beginning: "Фраза 3").exists, "a phrase no one set, \(map.value ?? "")")
            let pages = map.value as? String
            walk.element(id: "ml-notes").swipeLeft()
            walk.pause(1)
            if map.value as? String == pages { return }
        }
        throw walk.miss("the piece's end in six turns")
    }

    /// The ramp just turned on, from 0.7 to 1.0 by 0.05 every two rounds: its step made 0.1 by its +, and its end pulled sideways
    /// along the rail, whose length is the tempo's whole range, from 1.0 to between 0.8 and 0.9. Where the end then stands.
    func setRamp(_ walk: Walk) throws -> PieceTempo {
        let from = try walk.settled(walk.element("Начать с темпа"), "the ramp's beginning"), to = walk.element("Дойти до темпа")
        XCTAssertEqual(from.value as? String, PieceTempo(eighths: 101).number)
        XCTAssertEqual(walk.element("Через сколько кругов").value as? String, "2")
        let step = walk.element("Насколько быстрее")
        step.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        try walk.see("a step of 0.1") { step.value as? String == "0.1×" }
        let rail = to.frame.midX - from.frame.midX, middle = CGVector(dx: 0.5, dy: 0.5)
        let hold = to.coordinate(withNormalizedOffset: middle)
        hold.press(forDuration: 0.1, thenDragTo: hold.withOffset(CGVector(dx: -rail * 0.15 / 1.15, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.2)
        try walk.see("the ramp's end pulled") { to.value as? String != PieceTempo.own.number }
        let eighths = (to.value as? String)?.split { !$0.isNumber }.first.flatMap { Int($0) } ?? 0
        XCTAssertTrue((116...129).contains(eighths), "the ramp's end between 0.8 and 0.9: \(eighths)")
        walk.pause(0.5)
        XCTAssertEqual(to.value as? String, PieceTempo(eighths: eighths).number, "it stays where it was let go")
        return PieceTempo(eighths: eighths)
    }
}
