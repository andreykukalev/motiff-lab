import UIKit
import XCTest

/// Andrei's acceptance tests of milestone 04 (the issue is named at each), as far as the simulator can walk them and no
/// other journey does, on a Für Elise just opened: his steps by touch, what must happen by the probe and the screen. The
/// rest of them: the piece opened as it was left, «С начала пьесы» and the repeat with no place in PolkaOpeningUITests
/// (#1116, #1173), another piece and back in ScreensUITests (#1172), the falling notes in PolkaToolsUITests (#1119).
/// Pictures are those journeys' too. What only the ear, the Pencil or a real iPad tells stays Andrei's.
@MainActor
final class PolkaAcceptanceUITests: XCTestCase {
    private static let bars5to6 = 3120..<4560
    private static let bars5to8 = 3120..<5760

    /// #1116: stopped inside bars 5–8, the app closed as a musician closes it and opened again: the same piece, place and
    /// red line, silent, and Play goes on from the line.
    func testTheAppGoesOnFromWhereItStopped() throws {
        try opened("stopped") { walk in
            try choose(5, 8, Self.bars5to8, walk)
            // Slowly, so that neither stretch of the sound comes to the end of the round.
            try halfTheSpeed(walk)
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
            try walk.need(walk.said("Как вы оставили"), "the strip of the piece as it was left", timeout: 10)
            XCTAssertEqual(walk.tempo().value as? String, "50 %", "the speed it was left at")
            // The strip a touch opens closes after 3 s; this one stays until a place is chosen or the music starts.
            walk.pause(5)
            XCTAssertTrue(walk.button("С начала пьесы").exists, "the strip still says how the piece was left")

            let play = try walk.need(walk.button("Слушать место"), "Play of the place", timeout: 20)
            try walk.see("the sound ready", timeout: 30) { play.isEnabled }
            try walk.press(play, "Play, the one touch")
            let first = try walk.until("the music again", timeout: 10) { $0.on("playing") }
            XCTAssertGreaterThanOrEqual(first.int("tick") ?? 0, stopped - 1, "from the red line, not from the place's start")
            try walk.see("the strip gone as the music starts") { !walk.button("С начала пьесы").exists }
        }
    }

    /// #1170: a place round at 70 %, set by −, with nothing between its rounds; a touch of the notes moves the red line
    /// alone, and a page turned by the finger and back loses nothing.
    func testAPlaceSlowlyRoundAndRound() throws {
        try opened("slowly") { walk in
            try choose(5, 6, Self.bars5to6, walk)
            try walk.until("the repeat lit") { $0.on("loop") }
            for percent in [95, 90, 85, 80, 75, 70] { try slower(to: percent, walk) }
            try walk.press(walk.button("Слушать место"), "Play of the place")
            try Rounds(walk: walk, place: Self.bars5to6).unbroken(3, at: 70)
            let stopped = try pause(walk)

            @MainActor func kept(_ what: String) throws {
                try walk.until("\(what): the place kept, silent") { $0.ready && $0.span("sel") == Self.bars5to6 && !$0.on("playing") }
                XCTAssertEqual(walk.tempo().value as? String, "70 %", what)
            }
            try WorkedPiece.spot(of: 10, at: 0.3, walk).tap()
            try walk.until("the red line at the note touched") { $0.int("tick") != stopped && $0.int("tick") == 6480 }
            try kept("after a touch of the notes")

            let notes = walk.element(id: "ml-notes"), strip = walk.element(id: "ml-strip")
            let pages = strip.value as? String
            notes.swipeLeft()
            try walk.see("the next pages") { strip.value as? String != pages }
            try kept("on the next pages")
            notes.swipeRight()
            try walk.see("the first pages again") { strip.value as? String == pages }
            try kept("back on the first pages")
        }
    }

    /// #1118: the hand's one button while the music plays: left, right, both, with no panel, and nothing else changed.
    func testTheHandChangesWhileItPlays() throws {
        try opened("hand") { walk in
            try choose(5, 8, Self.bars5to8, walk)
            let hand = walk.element(id: "ml-hand")
            XCTAssertEqual(hand.label, "Руки: Обе. Сменить")
            try walk.press(walk.button("Слушать место"), "Play of the place")
            for next in ["Левая", "Правая", "Обе"] {
                try walk.press(hand, "the hand")
                try walk.see("the hand «\(next)»") { hand.label == "Руки: \(next). Сменить" }
                try walk.until("the music, the place and the repeat went on") {
                    $0.on("playing") && $0.on("loop") && $0.span("sel") == Self.bars5to8
                }
                XCTAssertEqual(walk.tempo().value as? String, "100 %", "the speed as it was")
                XCTAssertFalse(walk.element(id: "ml-panel").exists || walk.element(id: "ml-place-panel").exists, "no panel")
            }
            try Rounds(walk: walk, place: Self.bars5to8).listen(1)
            try pause(walk)
        }
    }

    /// #1171: only the musician's edges: two set at barlines, the second dragged a bar further, both there after the app is
    /// closed, and from the first phrase to the second with one touch while the music plays.
    func testOnesOwnPhrases() throws {
        try opened("own-phrases") { walk in
            let first = 0..<3120, second = 3120..<6480
            XCTAssertFalse(walk.button(beginning: "Фраза ").exists, "the app set no phrase by itself")
            try takePencil(walk)
            XCTAssertTrue(walk.button("Граница фразы").isSelected, "the pencil's first tool, the phrases' boundary, is on")
            try WorkedPiece.spot(of: 4, at: 0.98, walk).tap()
            try walk.need(walk.said("Граница поставлена"), "«Граница поставлена»")
            try walk.need(walk.said("Граница фразы после такта 4"), "the line after bar 4")
            try WorkedPiece.spot(of: 8, at: 0.98, walk).tap()
            try walk.need(walk.said("Граница фразы после такта 8"), "the line after bar 8")
            try WorkedPiece.spot(of: 8, at: 1, walk).press(forDuration: 0.1, thenDragTo: WorkedPiece.spot(of: 9, at: 0.98, walk))
            try walk.need(walk.said("Граница фразы после такта 9"), "the line a bar further")
            XCTAssertFalse(walk.said("Граница фразы после такта 8").exists, "the line has moved, not doubled")
            try putPencilAway(walk)

            // Closed with no place chosen and nothing played since: the lines are kept by themselves.
            try closeFromTheSwitcher(walk)
            walk.launch(["-ml-screens-spoken"])
            try walk.until("the piece again", timeout: 40) { $0.screen == "score" && $0.ready }
            try WorkedPiece.soundReady(walk)

            // The number the page draws: after a launch the app's own element for it may stand 38 points aside (run 51461049191).
            let drawn = walk.app.webViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Фраза 1")).firstMatch
            try walk.press(drawn, "number 1 over the notes")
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
        try opened("upbeat") { walk in
            let phrase = 0..<2880
            try takePencil(walk)
            try WorkedPiece.spot(of: 4, at: 0.75, walk).tap()
            try walk.need(walk.said("Граница фразы после такта 4"), "the line before the note touched, inside bar 4")
            try putPencilAway(walk)
            try walk.press(walk.button(beginning: "Фраза 1"), "number 1 over the notes")
            try walk.until("the place from the upbeat to the line") { $0.span("sel") == phrase }
            let block = walk.element(id: "ml-place")
            XCTAssertTrue(block.label.contains("затакта") && block.label.contains("долю 2"), "the place by bar and beat: \(block.label)")
            try walk.press(walk.button("Слушать место"), "Play of the phrase")
            try Rounds(walk: walk, place: phrase).unbroken(3)
            try pause(walk)

            try walk.press(block, "the bar numbers")
            try walk.press(walk.button("+1 после места"), "«До 5.»")
            try walk.until("the end at bar 5's, the beginning where it was") { $0.span("sel") == 0..<3840 }
        }
    }

    /// #1117: with «Отсчёт» off the music starts at once; on, a bar is counted before the first round alone; a change of
    /// the speed counts again, slower; Pause takes the count back; off again, at once. At 50 % the bar lasts 2.5 s.
    func testABarIsCountedOnceBeforeThePlace() throws {
        try opened("count-in") { walk in
            try choose(5, 6, Self.bars5to6, walk)
            try halfTheSpeed(walk)
            let rounds = Rounds(walk: walk, place: Self.bars5to6)
            let uncounted = try rounds.wait(after: play(walk), at: 50)
            XCTAssertLessThan(uncounted, 1.25, "no count: at once")
            try pause(walk)

            try countIn(on: true, walk)
            try toTheFirstNote(walk)
            let counted = try rounds.wait(after: play(walk), at: 50)
            XCTAssertGreaterThan(counted, 1.5, "a bar counted first")
            try rounds.unbroken(3, at: 50)
            try pause(walk)

            try toTheFirstNote(walk)
            try play(walk)
            walk.tempo().coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
            let again = try rounds.wait(after: Date(), at: 45)
            XCTAssertGreaterThan(again, 2, "counted from the start again, at 45 %")
            XCTAssertEqual(walk.tempo().value as? String, "45 %")
            try pause(walk)

            // Slower still: at 30 % the bar counts for 4.2 s, enough to see the count going and to stop inside it.
            for percent in [40, 35, 30] { try slower(to: percent, walk) }
            try toTheFirstNote(walk)
            let line = try pauseInTheCount(walk)
            XCTAssertEqual(line, Self.bars5to6.lowerBound, "Pause in the count: nothing has sounded")

            try countIn(on: false, walk)
            let off = try rounds.wait(after: play(walk), at: 30)
            XCTAssertLessThan(off, 1.25, "at once again")
            try pause(walk)
        }
    }

    /// #1174: under the metronome, which clicks before the music starts, two rounds at 70 %, two at 75 % and then 80 %,
    /// where it stays; the metronome and the ramp turned off leave the shelf.
    func testFasterEveryTwoRounds() throws {
        try opened("faster") { walk in
            try choose(5, 6, Self.bars5to6, walk)
            try placePanel(walk) { panel in
                try walk.press(panel.switches["Метроном"], "«Метроном» in the place's panel")
            }
            let chip = try walk.need(walk.element(id: "ml-metronome-chip"), "the metronome on the shelf")
            try walk.until("the notes silent") { !$0.on("playing") }

            let ramp = walk.app.switches["Ускорять по кругу"]
            try walk.press(walk.tempo(), "the per cent of the speed")
            try walk.press(ramp, "«Ускорять по кругу»")
            for (list, value) in [("начать с", "70 %"), ("дойти до", "80 %"), ("шаг", "+5 %"), ("через", "2 круга")] {
                try pick(value, in: list, walk)
            }
            walk.outside()
            try walk.see("«70 %» and «до 80» on the shelf") { walk.tempo().value as? String == "70 % → 80" }

            try walk.press(walk.button("Слушать место"), "Play of the place")
            var speeds: [Int: String] = [:]
            try Rounds(walk: walk, place: Self.bars5to6).listen(8, at: 70) { round, through in
                if (0.2...0.7).contains(through) { speeds[round] = walk.tempo().value as? String }
            }
            let heard = (1...8).map { speeds[$0]?.split(separator: " ").first.map(String.init) ?? "-" }
            XCTAssertEqual(heard, ["70", "70", "75", "75", "80", "80", "80", "80"], "the speed of each round")
            try pause(walk)

            try walk.press(chip, "the metronome's icon on the shelf")
            try walk.press(walk.element(id: "ml-panel").switches["Метроном"], "the metronome's switch")
            try walk.see("no metronome on the shelf") { !chip.exists }
            try walk.press(walk.tempo(), "the per cent of the speed")
            try walk.press(ramp, "«Ускорять по кругу» again")
            try walk.see("the ramp off") { ramp.value as? String == "0" }
            walk.outside()
            try walk.see("no «до 80» on the shelf") { (walk.tempo().value as? String)?.contains("→") == false }
        }
    }
}

// MARK: - The steps they share

private extension PolkaAcceptanceUITests {
    /// Für Elise just opened in landscape, no place and no phrases, its sound ready.
    func opened(_ name: String, _ body: (Walk) throws -> Void) throws {
        try WorkedPiece.launched(name, .light, of: self) { walk in
            try walk.openFurElise()
            try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
            try WorkedPiece.soundReady(walk)
            try body(walk)
        }
    }

    /// Bars `first` to `last` chosen as Andrei's tests say: a finger held on the first and led to the last without lifting,
    /// from its first note to the other's last one.
    func choose(_ first: Int, _ last: Int, _ place: Range<Int>, _ walk: Walk) throws {
        let to = try WorkedPiece.spot(of: last, at: 0.9, walk)
        try WorkedPiece.spot(of: first, at: 0.12, walk).press(forDuration: 1, thenDragTo: to)
        try walk.until("bars \(first)–\(last) the place") { $0.span("sel") == place }
    }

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

    /// Play and, while the bar is counted before the music, Pause by a second touch of the same spot: no look for
    /// «Пауза», which takes longer than a count (3.5 s from touch to touch). Where the red line then stands.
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

    /// The − of the shelf's speed, once.
    func slower(to percent: Int, _ walk: Walk) throws {
        walk.tempo().coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        try walk.see("«\(percent) %» between − and +") { walk.tempo().value as? String == "\(percent) %" }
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

    func halfTheSpeed(_ walk: Walk) throws {
        try walk.press(walk.tempo(), "the tempo's «Скорость»")
        try walk.press(walk.button("50 %"), "the preset «50 %»")
        walk.outside()
        try walk.see("half the speed") { walk.tempo().value as? String == "50 %" }
    }

    /// A tap on the first note of the chosen bars 5–6 itself, as Andrei's test says: at the very edge of the place, which
    /// a finger may also take hold of to move.
    func toTheFirstNote(_ walk: Walk) throws {
        try WorkedPiece.spot(of: 5, at: 0.12, walk).tap()
        try walk.until("the red line at the place's first note") { $0.int("tick") == Self.bars5to6.lowerBound }
    }

    func takePencil(_ walk: Walk) throws {
        try walk.press(walk.element(id: "ml-pencil"), "the pencil")
        try walk.need(walk.element(id: "ml-pencil-capsule"), "its panel in the title's place")
    }

    func putPencilAway(_ walk: Walk) throws {
        try walk.press(walk.element(id: "ml-pencil-done"), "«Готово»")
        try walk.see("the pencil's panel gone") { !walk.element(id: "ml-pencil-capsule").exists }
    }

    /// The piece leafed to its end by the finger: the two phrases on the first pages, no other anywhere.
    func onlyTwoPhrases(_ walk: Walk) throws {
        let strip = walk.element(id: "ml-strip")
        try walk.need(walk.button(beginning: "Фраза 1"), "the first phrase's number")
        try walk.need(walk.button(beginning: "Фраза 2"), "the second phrase's number")
        for _ in 1...6 {
            XCTAssertFalse(walk.button(beginning: "Фраза 3").exists, "a phrase no one set, \(strip.value ?? "")")
            let pages = strip.value as? String
            walk.element(id: "ml-notes").swipeLeft()
            walk.pause(1)
            if strip.value as? String == pages { return }
        }
        throw walk.miss("the piece's end in six turns")
    }

    /// The place's panel opened by the bar numbers, `body` in it, and closed by them again.
    func placePanel(_ walk: Walk, _ body: (XCUIElement) throws -> Void) throws {
        let panel = walk.element(id: "ml-place-panel")
        try walk.press(walk.element(id: "ml-place"), "the bar numbers")
        try walk.need(panel, "the place's panel")
        try body(panel)
        try walk.press(walk.element(id: "ml-place"), "the bar numbers again")
        try walk.see("the place's panel closed") { !panel.exists }
    }

    func countIn(on: Bool, _ walk: Walk) throws {
        try placePanel(walk) { panel in
            let count = panel.switches["Отсчёт"]
            try walk.see("«Отсчёт» \(on ? "off" : "on") before the touch") { count.value as? String == (on ? "0" : "1") }
            try walk.press(count, "«Отсчёт»")
            try walk.see("«Отсчёт» \(on ? "on" : "off")") { count.value as? String == (on ? "1" : "0") }
        }
    }

    /// `value` chosen in the drop-down `list` of the speed's popover, unless it stands there already. The presets over it
    /// have the same names, so the menu's line is the one that was not there before the list opened, once it stands still.
    func pick(_ value: String, in list: String, _ walk: Walk) throws {
        let named = walk.app.buttons.matching(NSPredicate(format: "label == %@", value))
        let face = walk.button(list)
        try walk.need(face, "«\(list)»")
        guard face.value as? String != value else { return }
        let before = named.allElementsBoundByIndex.map(\.frame)
        try walk.press(face, "«\(list)»")
        var line: CGRect?
        try walk.see("«\(value)» in the list «\(list)»") {
            let seen = line
            line = named.allElementsBoundByIndex.map(\.frame).first { !before.contains($0) }
            return line != nil && line == seen
        }
        guard let line else { return }
        walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: line.midX, dy: line.midY)).tap()
        try walk.see("«\(list) \(value)»") { face.value as? String == value }
    }
}
