import UIKit
import XCTest

/// Andrei's acceptance tests of milestone 04a on the panels put away by a touch of the empty paper (tests 5–9 of
/// «Тесты сборки 1.26», #1221 and #1222; canvas PS-13…PS-15), as far as the simulator can walk them. That the sheet's actions of
/// VoiceOver do the same and what they say is PolkaPanelsAwayTests'; whose each point of the sheet is,
/// tests/shared/sheet-taps.test.mjs'. A pinch on the margin and VoiceOver's own words stay for the hand.
@MainActor
final class PolkaPanelsAwayUITests: XCTestCase {
    private static let bars5to6 = 3120..<4560
    private static let bars6to7 = 3840..<5280
    private static let bars6to8 = 3840..<5760

    func testThePanelsGoWhileThePlaceSounds() throws { try whileItSounds(.light) }
    func testThePanelsGoWhileThePlaceSoundsDark() throws { try whileItSounds(.dark) }
    func testThePanelsGoWhileThePlaceSoundsInHalfTheScreen() throws { try whileItSounds(.half) }

    /// Test 5: the panels go and come with a touch, the sound, the place and the notes staying as they are; they do not come
    /// back by themselves; a touch where the shelf was brings them back too. The line of the first time is the picture's:
    /// VoiceOver, whose tree the walk reads, is not told of it. The launch says it has not been shown, whatever ran before.
    private func whileItSounds(_ look: ScreensLook) throws {
        try WorkedPiece.journey("away-sound", look, of: self, ["-motiff.hint.paper", "<false/>"]) { piece in
            let walk = piece.walk, paper = SheetPaper(walk: walk)
            try piece.next(WorkedPiece.second)
            try piece.play()
            let pause = try walk.settled(walk.button("Пауза"), "Pause").frame
            let shelf = walk.element(id: "ml-shelf").frame

            @MainActor func goesOn(_ what: String) throws {
                try walk.until("\(what): the same place sounds round") { $0.on("playing") && $0.on("loop") && $0.span("sel") == WorkedPiece.second }
            }
            let bar = walk.element("такт 6").frame
            try paper.hide()
            walk.shot("away-1-first-time", settle: 0)
            // In portrait the page follows the sound by itself meanwhile.
            if look.wide { XCTAssertEqual(walk.element("такт 6").frame, bar, "the notes have not moved") }
            try goesOn("the panels away")
            try Rounds(walk: walk, place: WorkedPiece.second).listen(1)
            try paper.stay(away: true, after: "a round")
            walk.shot("away-2-notes-alone")

            try paper.show()
            try goesOn("the panels back")
            XCTAssertEqual(try walk.settled(walk.button("Пауза"), "Pause again").frame, pause, "the shelf where it was")
            try paper.hide()
            try paper.show(paper.point(shelf.midX, shelf.midY))
            try goesOn("the panels back by the shelf's place")
            try piece.pause()
        }
    }

    /// П1 of milestone 01: «Инструменты» go with the rest and are open again, at the row they were scrolled to, by
    /// the margin in landscape and in portrait; the notes have the panel's room meanwhile, wider, and are as they were after it. That no line is cut at the foot is the picture's (`tests/pages/cut-line.mjs`).
    func testTheOpenPanelComesBack() throws {
        try WorkedPiece.untouched("away-panel", of: self) { walk in
            try PieceControls(walk: walk).choose(6, 7, Self.bars6to7)
            for (landscape, side) in [(true, "land"), (false, "port")] {
                try turn(walk, landscape: landscape)
                let (button, panel) = ("ml-tools", "ml-tools-panel")
                try walk.press(walk.element(id: button), "«\(button)»")
                walk.element(id: "ml-panel").swipeUp(velocity: .slow)
                let open = try walk.settled(walk.element(id: panel), "«\(panel)» open").frame
                let notes = walk.element(id: "ml-notes").frame, line = walk.element("такт 6").frame.minY
                let paper = SheetPaper(walk: walk)
                try paper.hide()
                let alone = try walk.settled(walk.element(id: "ml-notes"), "the notes alone").frame
                XCTAssertEqual(alone.width, walk.app.windows.firstMatch.frame.width, accuracy: 1)
                XCTAssertGreaterThanOrEqual(alone.height, notes.height)
                try walk.settled(walk.element("такт 6"), "the chosen bar still in view")
                walk.shot("away-panel-\(panel)-\(side)")
                try paper.show()
                XCTAssertEqual(try walk.settled(walk.element(id: panel), "«\(panel)» open again").frame, open)
                let back = try walk.settled(walk.element("такт 6"), "the chosen bar with the panel again").frame
                XCTAssertEqual(back.minY, line, accuracy: 2, "the notes as they were")
                try walk.press(walk.element(id: button), "«\(button)» again")
                try walk.see("«\(panel)» closed by its button") { !walk.element(id: panel).exists }
                try walk.until("the place as it was") { $0.span("sel") == Self.bars6to7 && $0.on("panels") }
            }
        }
    }

    private func turn(_ walk: Walk, landscape: Bool) throws {
        XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
        try walk.see("the iPad turned") {
            let window = walk.app.windows.firstMatch.frame
            return (window.width > window.height) == landscape
        }
    }

    /// П2 of milestone 01: what lies on top closes with the first touch, the panels go with the next and are back without
    /// it: the place's panel, landscape and portrait, and the tempo's window; a touch of the piece's map is no touch of the paper. The stylus is a hand's step.
    func testWhatLiesOnTopClosesFirst() throws {
        try WorkedPiece.untouched("away-top", of: self) { walk in
            let paper = SheetPaper(walk: walk), map = walk.map
            try PieceControls(walk: walk).choose(6, 7, Self.bars6to7)
            for landscape in [true, false] {
                try turn(walk, landscape: landscape)
                try walk.press(walk.element(id: "ml-place"), "the place's numbers")
                try walk.settled(walk.element(id: "ml-place-panel"), "the place's panel")
                paper.left().tap()
                try walk.see("the place's panel closed") { !walk.element(id: "ml-place-panel").exists }
                try paper.stay(away: false, after: "the panel closed")
                try walk.until("the place as it was") { $0.span("sel") == Self.bars6to7 }
                walk.shot("away-top-\(landscape ? "land" : "port")")
                try paper.hide()
                try paper.show()
                XCTAssertFalse(walk.element(id: "ml-place-panel").exists, "it stays closed")
            }
            let half = walk.button(PieceTempo.half.preset)
            try walk.press(walk.tempo(), "the shelf's tempo")
            try walk.settled(half, "the tempo's window")
            paper.left().tap()
            try walk.see("the tempo's window closed") { !half.exists }
            try paper.stay(away: false, after: "the window closed")

            // The map lies on top of nothing: led by it, the sheet is paper at once, and the margin's next touch puts the panels away.
            let pages = map.value as? String
            map.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
            try walk.see("the sheet led by the map") { map.value as? String != pages }
            try paper.stay(away: false, after: "a touch of the map")
            try paper.hide()
        }
    }

    /// П4 of milestone 01, steps 1 and 2: over the lanes everything but the notes goes with a touch of the empty margin beside them, the lanes
    /// too, the sound staying, and is back as it was with a touch of the margin beside the notes.
    func testThePanelsGoOverTheLanes() throws {
        try WorkedPiece.journey("away-lanes", .light, of: self) { piece in
            let walk = piece.walk, paper = SheetPaper(walk: walk)
            try piece.next(WorkedPiece.second)
            try walk.press(walk.element(id: "ml-falling"), "«Падающие ноты» on the shelf")
            try walk.see("the lanes drawn", timeout: 20) { walk.button("Сколько тактов видно: больше").isEnabled }
            try piece.play()
            let lanes = try walk.settled(walk.element(id: "ml-lanes"), "the lanes").frame
            try paper.hide(paper.point(lanes.minX + SheetPaper.edge, lanes.minY + lanes.height * 0.4))
            try walk.until("the place still sounds round") { $0.on("playing") && $0.span("sel") == WorkedPiece.second }
            walk.shot("away-lanes-alone")
            try paper.show()
            XCTAssertEqual(try walk.settled(walk.element(id: "ml-lanes"), "the lanes").frame, lanes, "the lanes as high as they were")
            try walk.until("it sounds on") { $0.on("playing") }
            try walk.press(walk.button("Закрыть"), "the ×")
            try piece.pause()
        }
    }

    /// Test 7: with the panels away the place's edge, the red line, a phrase's number and the notes work as they do with
    /// them, and none of it brings them back or puts them away.
    func testTheNotesWorkWithThePanelsAwayAndThere() throws {
        try WorkedPiece.journey("away-work", .light, of: self) { piece in
            let walk = piece.walk, paper = SheetPaper(walk: walk)
            for away in [true, false] {
                try PieceControls(walk: walk).choose(6, 7, Self.bars6to7)
                if away { try paper.hide() }
                try WorkedPiece.spot(of: 7, at: 1, walk).press(forDuration: 0.1, thenDragTo: WorkedPiece.spot(of: 8, at: 0.98, walk))
                try walk.until("the edge a bar further") { $0.span("sel") == Self.bars6to8 }
                try paper.stay(away: away, after: "the edge moved")

                try WorkedPiece.spot(of: 10, at: 0.3, walk).tap()
                let line = try walk.until("the red line in bar 10") { $0.int("tick") == 6480 }.int("tick") ?? 0
                try WorkedPiece.spot(of: 10, at: 0.2, walk).press(forDuration: 0.1, thenDragTo: WorkedPiece.spot(of: 10, at: 0.85, walk))
                try walk.until("the red line after the finger, silent, the place as it was") {
                    ($0.int("tick") ?? 0) > line && !$0.on("playing") && $0.span("sel") == Self.bars6to8
                }
                // It stays there: a click WebKit sent after the drag took it back 45 ms later (run 51524775776).
                try paper.stay(away: away, after: "the red line led")
                XCTAssertGreaterThan(walk.probe()?.int("tick") ?? 0, line, "the red line where the finger left it")

                try walk.press(PieceControls(walk: walk).number(ofPhrase: 3), "number 3 over the notes")
                try piece.chosen(WorkedPiece.third)
                try paper.stay(away: away, after: "a phrase's number")

                for (bar, tick) in [(10, 6480), (9, WorkedPiece.third.lowerBound)] {
                    try WorkedPiece.spot(of: bar, at: bar == 9 ? 0.12 : 0.3, walk).tap()
                    try walk.until("the red line at the note touched in bar \(bar)") { $0.int("tick") == tick }
                    try paper.stay(away: away, after: "a note of bar \(bar)")
                }
                if away { try paper.show() }
                try walk.press(walk.button("Снять место"), "«Снять место»")
            }
        }
    }

    /// Test П5 of milestone 01: with the panels away the answer to an edge moved stands in the middle of the screen's foot;
    /// its «Вернуть» brings the place back and not the panels.
    func testTheAnswerIsSeenWithThePanelsAway() throws {
        try WorkedPiece.untouched("away-told", of: self) { walk in
            let paper = SheetPaper(walk: walk)
            try PieceControls(walk: walk).choose(6, 7, Self.bars6to7)
            try paper.hide()
            try WorkedPiece.spot(of: 7, at: 1, walk).press(forDuration: 0.1, thenDragTo: WorkedPiece.spot(of: 8, at: 0.98, walk))
            try walk.until("the edge a bar further") { $0.span("sel") == Self.bars6to8 }
            let back = try walk.settled(walk.button(beginning: "Вернуть"), "the answer's «Вернуть»").frame
            let screen = walk.app.windows.firstMatch.frame
            XCTAssertGreaterThan(back.minY, screen.maxY - 60, "50 from the screen's edge (NE-21)")
            XCTAssertTrue((screen.width * 0.3...screen.width * 0.8).contains(back.midX), "in its middle")
            walk.shot("away-told", settle: 0)
            try walk.press(walk.button(beginning: "Вернуть"), "«Вернуть»")
            try walk.until("the place before, the panels away") { $0.span("sel") == Self.bars6to7 && $0["panels"] == "0" }
        }
    }

    /// Test 8: what lies beside the buttons, a swipe and a long press on the margin leave the panels; a touch at the very
    /// edge of the screen puts them away and turns no page.
    func testThePanelsStayWhenTheFingerMisses() throws {
        try WorkedPiece.untouched("away-chance", of: self) { walk in
            let paper = SheetPaper(walk: walk), map = walk.map
            let metronome = walk.element(id: "ml-metronome-settings").frame
            let arrow = walk.button(beginning: "Назад").frame
            let pencil = walk.element(id: "ml-pencil").frame
            paper.point((metronome.maxX + arrow.minX) / 2, arrow.midY).tap()
            try paper.stay(away: false, after: "a touch between the shelf's buttons")
            paper.point(pencil.minX - 60, pencil.midY).tap()
            try paper.stay(away: false, after: "a touch of the top bar beside its buttons")

            let pages = map.value as? String
            let notes = walk.element(id: "ml-notes").frame
            let right = paper.point(notes.maxX - SheetPaper.margin, notes.midY)
            // A third of the notes' width: more than half of a page's step (642 of the 13-inch iPad's 1376) and less than the
            // whole, past which the sheet goes two pages on and the one swipe back is not enough (run 51501117254).
            right.press(forDuration: 0.05, thenDragTo: paper.point(notes.maxX - SheetPaper.margin - notes.width / 3, notes.midY))
            try walk.see("the next page by a swipe from the margin") { (map.value as? String)?.contains("стр. 2–3") == true }
            try paper.stay(away: false, after: "a swipe from the margin")
            walk.element(id: "ml-notes").swipeRight()
            try walk.see("the first pages again") { map.value as? String == pages }
            paper.left().press(forDuration: 2)
            try paper.stay(away: false, after: "two seconds on the margin")
            try walk.until("nothing chosen by it") { $0.span("sel") == nil && !$0.on("playing") }

            for edge in [notes.minX + SheetPaper.edge, notes.maxX - SheetPaper.edge] {
                try paper.hide(paper.point(edge, notes.midY))
                try paper.show()
                XCTAssertEqual(map.value as? String, pages, "no page turned at the edge")
            }
            map.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
            try walk.see("the sheet led by the map") { map.value as? String != pages }
            try paper.stay(away: false, after: "a touch of the map")
        }
    }

    /// Test 5, steps 6–9: the panels put away while the two bars are counted (5 s at half the tempo; both touches go by places found
    /// before): the count goes on, then the music. Its digits are the picture's, for VoiceOver is not told of them.
    func testTheCountGoesOnWithThePanelsAway() throws {
        try WorkedPiece.untouched("away-count", of: self) { walk in
            let controls = PieceControls(walk: walk), paper = SheetPaper(walk: walk)
            try controls.choose(5, 6, Self.bars5to6)
            try controls.speed(.half)
            try controls.countIn(on: true)
            let sound = try walk.settled(walk.button("Слушать место"), "Play of the place").frame
            let play = paper.point(sound.midX, sound.midY), margin = paper.left()
            play.tap()
            margin.tap()
            let counted = try walk.until("the panels away, the count going") { $0["panels"] == "0" && $0.on("playing") }
            XCTAssertEqual(counted.int("tick"), Self.bars5to6.lowerBound, "no note yet")
            walk.shot("away-count-1-digits", settle: 0)
            try walk.until("the music after the count, the panels still away", timeout: 10) {
                ($0.int("tick") ?? 0) > Self.bars5to6.lowerBound && $0["panels"] == "0"
            }
            walk.shot("away-count-2-music", settle: 0)
            try paper.show()
            try walk.press(walk.button("Пауза"), "Pause")
        }
    }

    /// Test П3 of milestone 01, as part 10 of 30 December has it: a take goes on with the panels away, its plaque with the time, «Пауза» and «Стоп» at the notes'
    /// top right corner; stopped there, the panels stay away and the take is in its card. The walk's microphone hears a tone: what was
    /// played is heard on the iPad.
    func testATakeIsStoppedWithThePanelsAway() throws {
        try WorkedPiece.journey("away-take", .light, of: self, ["-ml-screens-microphone"]) { piece in
            let walk = piece.walk, paper = SheetPaper(walk: walk)
            try piece.next(WorkedPiece.second)
            try piece.tool("Записать себя")
            try walk.press(walk.element(id: "ml-takes-record"), "the record button")
            try walk.need(piece.inPanel("Остановить запись"), "the take recorded", timeout: 10)
            let sign = walk.element(id: "ml-takes-plaque"), pause = walk.element(id: "ml-takes-plaque-pause")
            XCTAssertFalse(sign.exists, "with its panel in view the panel says so")
            try paper.hide()
            let place = try walk.settled(sign, "the take's plaque").frame
            let screen = walk.app.windows.firstMatch.frame
            XCTAssertEqual(place.maxX, screen.maxX - 14, accuracy: 1)
            XCTAssertEqual(place.height, 56, accuracy: 1)
            walk.shot("away-take-1-sign", settle: 0)
            try walk.press(pause, "«Пауза»")
            try walk.see("it stands") { pause.label == "Продолжить" }
            try walk.press(pause, "«Продолжить»")
            try walk.press(walk.element(id: "ml-takes-plaque-stop"), "«Стоп»")
            try walk.need(walk.element(id: "ml-takes-plaque-again"), "the take made", timeout: 10)
            try walk.press(walk.element(id: "ml-takes-plaque-close"), "the plaque's ×")
            try walk.see("the plaque gone") { !sign.exists }
            try paper.stay(away: true, after: "«Стоп»")
            try paper.show()
            try walk.need(piece.inPanel("Слушать: Дубль 1"), "the take kept", timeout: 10)
            walk.shot("away-take-2-kept")
        }
    }

    /// Test 6, steps 6–8: a piece opens with its panels, whether the app was closed with them away or they were put away and brought
    /// back before. The app closed by the musician's own hand is #1116's.
    func testAPieceOpensWithItsPanels() throws {
        try WorkedPiece.untouched("away-reopened", of: self) { walk in
            let paper = SheetPaper(walk: walk)
            try paper.hide()
            walk.launch([])
            try walk.until("the same piece with its panels", timeout: 40) { $0.screen == "score" && $0.ready && $0.on("panels") }
            try WorkedPiece.soundReady(walk)
            try paper.hide()
            try paper.show()
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.press(walk.button("Продолжить: Für Elise"), "«Продолжить» on «Недавние»", timeout: 10)
            try walk.until("the piece with its panels again", timeout: 30) { $0.screen == "score" && $0.ready && $0.on("panels") }
        }
    }

    /// Test 6 of 1.26: a touch of the paper where a panel was, in either orientation, brings the panels back: over the notes, and at the foot beside
    /// them, where the notes stand now (E-paper-33).
    func testTheCleanPaperBringsThePanelsBack() throws {
        try WorkedPiece.untouched("away-clean", of: self) { walk in
            let paper = SheetPaper(walk: walk)
            for landscape in [true, false] {
                try turn(walk, landscape: landscape)
                let map = try walk.settled(walk.map, "the piece's map").frame
                let library = walk.button("Библиотека").frame, screen = walk.app.windows.firstMatch.frame
                for place in [CGPoint(x: screen.midX, y: library.midY), CGPoint(x: SheetPaper.margin, y: map.midY), CGPoint(x: SheetPaper.margin, y: screen.maxY - 40)] {
                    try paper.hide()
                    try paper.show(paper.point(place.x, place.y))
                }
            }
        }
    }

    /// #1238: a click of a mouse or a trackpad on the paper does as a finger's touch, and leaves the place.
    func testAClickOnThePaperHidesThePanels() throws {
        XCTAssertTrue(XCUIDevice.shared.supportsPointerInteraction, "the simulator's iPad takes a pointer")
        try WorkedPiece.untouched("away-click", of: self) { walk in
            let paper = SheetPaper(walk: walk)
            try PieceControls(walk: walk).choose(6, 7, Self.bars6to7)
            paper.left().click()
            try paper.gone("a click on the margin")
            paper.left().click()
            try paper.there("another click")
            try walk.until("the place as it was") { $0.span("sel") == Self.bars6to7 }
        }
    }

    /// The pencil's layers (behavior.md, 4.11.9): a touch of the margin leaves the notes and the sign, which brings its panel alone, and «Меню» the rest.
    func testThePaperLeavesTheNotesAndThePencilsSign() throws {
        try WorkedPiece.untouched("away-pencil", of: self) { walk in
            let controls = PieceControls(walk: walk), paper = SheetPaper(walk: walk)
            let boundaries = walk.app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Граница фразы после"))
            try controls.takePencil()
            try WorkedPiece.spot(of: 4, at: 0.98, walk).tap()
            try walk.need(walk.said("Граница фразы после такта 4"), "the line after bar 4")
            try paper.stay(away: false, after: "a boundary set")
            XCTAssertEqual(boundaries.count, 1, "the one boundary")
            paper.left().tap()
            try paper.gone("the margin touched with the pencil")
            XCTAssertTrue(boundaries.count == 1 && !walk.element(id: "ml-pencil-capsule").exists, "nothing set by it, and the panel gone with them")
            try walk.press(walk.element(id: "ml-pencil-sign"), "the pencil's sign")
            try walk.need(walk.element(id: "ml-pencil-capsule"), "its panel")
            walk.shot("away-pencil-2-panel")
            try walk.press(walk.element(id: "ml-pencil-capsule").buttons["Отменить"], "«Отменить» of the pencil")
            try walk.see("the boundary taken back") { boundaries.count == 0 }
            try walk.press(walk.element(id: "ml-pencil-menu"), "«Меню» of the pencil")
            try paper.there("«Меню»")
            try controls.putPencilAway()
            try paper.hide()
            try paper.show()
        }
    }

    /// Test 9: the panels put away in «Ещё»; the touch of the paper is the first line of «Что делает касание». The arrows
    /// turn the pages with the panels away, so the keys come to the notes then. That Escape brings the panels back is
    /// PolkaPanelsAwayTests' and a hand's on a real keyboard: the simulator gives the app no Escape of the walk (6 of 6 in
    /// run 51524775776, the arrows 8 of 8).
    func testThePanelsGoWithoutATouchOfThePaper() throws {
        try WorkedPiece.untouched("away-more", of: self) { walk in
            let paper = SheetPaper(walk: walk)
            let across = walk.probe()?.int("across")
            try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
            try walk.need(walk.button("Спрятать панели"), "«Спрятать панели»")
            walk.shot("away-more-1-line")
            try walk.press(walk.button("Спрятать панели"), "«Спрятать панели»")
            try paper.gone("«Спрятать панели»")
            walk.app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
            try walk.until("the next pages by the right arrow") { ($0.int("across") ?? 0) > (across ?? 0) }
            walk.app.typeKey(XCUIKeyboardKey.leftArrow.rawValue, modifierFlags: [])
            try walk.until("the first pages by the left arrow") { $0.int("across") == across }
            try paper.stay(away: true, after: "the arrows")
            try paper.show()

            try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
            try walk.press(walk.button("Что делает касание"), "«Что делает касание»")
            let first = try walk.settled(walk.said("Касание пустой бумаги"), "the touch of the paper in the list").frame
            XCTAssertLessThan(first.midY, try walk.settled(walk.said("Касание ноты"), "the touch of a note").frame.midY, "it is the first line")
            try walk.need(walk.said("Ещё одно касание возвращает всё как было"), "what it does")
            walk.shot("away-more-2-touches")
            try walk.press(walk.button("Закрыть"), "«Закрыть»")
        }
    }
}
