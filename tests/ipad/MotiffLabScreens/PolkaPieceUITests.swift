import UIKit
import XCTest

/// The piece screen of the kit «Полка» (Workspace/PolkaPiece), launched on a library
/// cleared by the walk: Für Elise, the starter piece, opened from the library's first-launch page (PolkaLibraryUITests). In landscape and in portrait the frame is there (the
/// top bar's way back, the notes, the strip, the shelf's place and Play) and pictured; a double tap on the notes chooses
/// a bar and the place's block names it; with `-ml-polka-panel` a sample panel stands in its place (beside the notes in
/// landscape, under them in portrait with «Выше или ниже»), and a turn of the iPad keeps the place and the panel. With a
/// place, the shelf's items act once the sound has loaded (B-62 to B-65, C-04, C-05: «Повтор», the arrows that say «Своих фраз нет»
/// without an own phrase, the hand that goes round its three states, the place's panel with «+1 перед местом» and «+1 после места» with «Убрать такт N», the tempo's popover), the overview strip scrolls the notes and leaves the place and the cursor (C-07), the one cursor follows a new place and «Вернуть» as the probe says (C-03), «Ещё» offers how to read (B-102, with «Полстраницы вперёд»), sight-reading shows only the notes until
/// its exit slider is slid to its end (D-01…D-03; a tap or a drag halfway does not leave) and «Что делает касание» opens over the piece (B-70);
/// portrait and the dark theme are pictured when the pictures are asked for (SCREENS_DIR).
@MainActor
final class PolkaPieceUITests: XCTestCase {
    func testLandscape() throws { try frame(.landscapeLeft) }

    func testPortrait() throws { try frame(.portrait) }

    func testPanelInBothOrientations() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-piece-panel", dark: false, test: self)
        walk.launch(["-ml-screens-reset", "-ml-polka-panel"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        try walk.need(walk.button("Закрыть панель"), "the sample panel", timeout: 20)
        walk.shot("polka-piece-panel-land")
        XCUIDevice.shared.orientation = .portrait
        try walk.need(walk.button("Панель выше или ниже: перетащите край или коснитесь"), "«Выше или ниже» in portrait")
        XCTAssertTrue(walk.button("Закрыть панель").exists, "the panel stays open through a turn")
        walk.shot("polka-piece-panel-port")
        try walk.press(walk.button("Панель выше или ниже: перетащите край или коснитесь"), "«Выше или ниже»")
        walk.shot("polka-piece-panel-port-higher")
        try walk.press(walk.button("Закрыть панель"), "the panel's close")
        XCTAssertFalse(walk.button("Закрыть панель").exists, "the panel goes")
    }

    func testShelfAndReading() throws { try shelfAndReading(.landscapeLeft, dark: false) }

    func testShelfAndReadingPortrait() throws {
        try Walk.picturesAsked()
        try shelfAndReading(.portrait, dark: false)
    }

    func testShelfAndReadingDark() throws {
        try Walk.picturesAsked()
        try shelfAndReading(.landscapeLeft, dark: true)
        try shelfAndReading(.portrait, dark: true)
    }

    private func shelfAndReading(_ orientation: UIDeviceOrientation, dark: Bool) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let name = "polka-piece-shelf-" + (orientation.isLandscape ? "land" : "port") + (dark ? "-dark" : "")
        let walk = Walk(tag: name, dark: dark, test: self)
        walk.launch(["-ml-screens-reset"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        // The notes on their page before the double tap, as the screen's own journey waits (landscape above).
        try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
        try walk.need(walk.button("Слушать пьесу"), "Play with no place", timeout: 20)
        walk.app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).doubleTap()
        try walk.need(walk.button("Слушать место"), "Play of the place chosen", timeout: 6)
        // The place's items act once the sound has loaded.
        try walk.press(walk.button("Повтор, играть место по кругу"), "«Повтор» once the sound has loaded", timeout: 30)
        XCTAssertFalse(walk.element("+1 перед местом").exists, "the place's switches live in its panel, not on the shelf")
        // The arrows are always on the shelf (Andrei's answer 2 of 21.12): with no own phrases a press says so.
        // Dimmed, the arrow's name says why (kit rules of 22.12, B-01).
        try walk.need(walk.button("Предыдущая фраза. Своих фраз нет"), "the arrow to the phrase before")
        try walk.press(walk.button("Следующая фраза. Своих фраз нет"), "the arrow to the next phrase, with no own phrases")
        try walk.need(walk.said("Своих фраз нет"), "the notice of the arrow")
        walk.shot(name)
        try hand(walk)
        try oneCursor(walk, otherBarAt: orientation.isLandscape ? 0.45 : 0.6)
        // The place's panel, from its block: a popover in landscape, the screen's panel from the bottom in portrait.
        let block = walk.element(id: "ml-place")
        try walk.press(block, "the place's block")
        try walk.need(walk.element(id: "ml-place-panel"), "the place's panel")
        walk.shot(name + "-panel")
        try leadBar(walk)
        try addBar(walk, name)
        try walk.press(block, "the place's block again")
        try walk.see("the place's panel gone") { !walk.element(id: "ml-place-panel").exists }
        try strip(walk, name)
        try speed(walk, name)
        try ownTempo(walk, name)
        try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
        try walk.need(walk.button("Лентой"), "«Листать: лентой»")
        try halfPageSwitch(walk)
        walk.shot(name + "-more")
        try walk.press(walk.button(beginning: "Игра с листа"), "«Игра с листа»")
        try walk.settled(walk.element("Игра с листа"), "the sight-reading cover")
        XCTAssertFalse(walk.button("Библиотека").exists, "only the notes show while sight-reading")
        walk.shot(name + "-sight")
        try sightReadingExit(walk)
        try touchGuide(walk, name)
        try details(walk, name)
    }

    /// Sight-reading's exit slider (kit «Игра с листа: выход сдвигом», D-01…D-03), touched by place from its handle at
    /// rest, as a finger would: a tap and a drag halfway spring back and the pages stay (E-sight-1); a drag past its end
    /// leaves.
    private func sightReadingExit(_ walk: Walk) throws {
        let slider = try walk.settled(walk.button("Выйти из игры с листа"), "the exit slider at the top")
        let origin = walk.app.coordinate(withNormalizedOffset: .zero)
        let handle = origin.withOffset(CGVector(dx: slider.minX + slider.height / 2, dy: slider.midY))
        handle.tap()
        walk.pause(1)
        XCTAssertFalse(walk.button("Библиотека").exists, "a tap on the slider does not leave")
        handle.press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: slider.midX, dy: slider.midY)))
        walk.pause(1)
        XCTAssertFalse(walk.button("Библиотека").exists, "a drag halfway springs back")
        handle.press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: slider.maxX + 20, dy: slider.midY)))
        try walk.need(walk.button("Библиотека"), "the screen back after the slider was slid to its end", timeout: 6)
    }

    /// The hand on the shelf (kit of 23.12): each touch goes to the next one, both, right, left, both, and its name says
    /// which sounds.
    private func hand(_ walk: Walk) throws {
        let hand = try walk.need(walk.element(id: "ml-hand"), "the hand on the shelf")
        for next in ["Правая", "Левая", "Обе"] {
            try walk.press(hand, "the hand")
            try walk.see("the hand «\(next)»") { hand.label == "Руки: \(next). Сменить" }
        }
    }

    /// The one cursor (17.12, kit «Курсор звука, место и что звучит», C-03; brief 6.8.4 item 6), checked in the app's state
    /// (the probe's `sel`, `tick`, `loop`, `playing`), not the picture: with «Повтор» on and the place playing round, a
    /// double tap on another bar of the first system (at `x` across the screen) makes it the place and takes the cursor to
    /// its start, playing on; «Вернуть» brings the place before back and the cursor into it, still playing; then
    /// the sound pauses.
    private func oneCursor(_ walk: Walk, otherBarAt x: CGFloat) throws {
        let chosen = try walk.until("the place chosen") { $0.span("sel") != nil }
        guard let place = chosen.span("sel") else { return }
        func cursor(in span: Range<Int>, _ probe: Probe) -> Bool {
            probe.int("tick").map { span.contains($0) } ?? false
        }
        if !chosen.on("loop") { try walk.press(walk.button("Повтор, играть место по кругу"), "«Повтор» on") }
        try walk.press(walk.button("Слушать место"), "Play of the place")
        try walk.until("the place playing round", timeout: 10) { $0.on("playing") && $0.on("loop") && cursor(in: place, $0) }
        walk.app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.25)).doubleTap()
        try walk.until("another bar the place, the cursor at its start, playing on", timeout: 6) { probe in
            guard let now = probe.span("sel"), now != place else { return false }
            return probe.on("playing") && cursor(in: now, probe)
        }
        try walk.press(walk.button("Вернуть"), "the new place's «Вернуть»")
        try walk.until("the place before, the cursor back in it, playing on", timeout: 6) { probe in
            probe.span("sel") == place && probe.on("playing") && cursor(in: place, probe)
        }
        try walk.press(walk.button("Пауза"), "Pause")
        try walk.until("the sound paused") { !$0.on("playing") }
    }

    /// «+1 перед местом» in the place's panel (C-04, brief 4.4.3), checked in the app's state (the probe's `sounds`, what the player sounds): on,
    /// the switch is chosen, what sounds starts before the place and ends with it, and the place stays as it was; off
    /// again, what sounds is the place alone, as the rest of the walk plays it. The switch is a toggle to VoiceOver, so it
    /// is found whatever its kind. The walk's place is no bar of the piece's start, so the switch must act here.
    private func leadBar(_ walk: Walk) throws {
        let lead = walk.element("+1 перед местом")
        let chosen = try walk.until("the place chosen") { $0.span("sel") != nil }
        guard let place = chosen.span("sel") else { return }
        guard lead.isEnabled else {
            XCTFail("«+1 перед местом» cannot act on the walk's place \(place) (the piece's first bar?): its step is not walked")
            return
        }
        try walk.press(lead, "«+1 перед местом» on")
        try walk.until("what sounds starts a bar before the place and ends with it, the place as it was") { probe in
            guard let sounds = probe.span("sounds") else { return false }
            return probe.span("sel") == place && sounds.lowerBound < place.lowerBound && sounds.upperBound == place.upperBound
        }
        try walk.see("«+1 перед местом» chosen") { lead.isSelected || lead.value as? String == "1" }
        try walk.press(lead, "«+1 перед местом» off")
        try walk.until("the place alone sounds again") { $0.span("sounds") == place && $0.span("sel") == place }
        try walk.see("«+1 перед местом» off") { !lead.isSelected && lead.value as? String != "1" }
    }

    /// «+1 после места» in the place's panel (C-05, brief 4.3.13): the place one bar longer at its end, told with «Убрать такт N», which takes
    /// the bar back.
    private func addBar(_ walk: Walk, _ name: String) throws {
        let chosen = try walk.until("the place chosen") { $0.span("sel") != nil }
        guard let place = chosen.span("sel") else { return }
        try walk.press(walk.button(beginning: "+1 после места"), "«+1 после места»")
        // The notice stays the kit's 4 s: its «Убрать такт N» is looked for and pressed first, the probe asked after (as
        // #1050 for the segments). Run 50307224336 asked the probe first and the place stayed a bar longer. The notice's
        // «Убрать такт N» is only offered for a place a bar longer (Notice.made), so finding it shows the bar was added.
        let remove = walk.button(beginning: "Убрать такт")
        try walk.press(remove, "the notice's «Убрать такт N»")
        do {
            try walk.until("the place as it was before the bar") { $0.span("sel") == place }
        } catch {
            // Whether the way back is still offered tells a touch that never reached it from an Undo that did not take
            // the bar back; the miss's buttons say what the screen offers.
            throw walk.miss("the place as it was before the bar (\(place)): not so after 5 s; «Убрать такт N» "
                + (remove.exists ? "still offered: «\(remove.label)»" : "gone, so it was pressed or its notice ended"))
        }
        // The picture of the notice comes from a second bar, left added: a shot taken before the press above outlasted
        // the notice's 4 s on the screenshots run 50320352373. The steps after this one read the place afresh.
        guard walk.pictures else { return }
        try walk.press(walk.button(beginning: "+1 после места"), "«+1 после места» for the picture")
        try walk.need(walk.button(beginning: "Убрать такт"), "the notice with «Убрать такт N»")
        walk.shot(name + "-added", settle: 0)
    }

    /// The whole-piece strip (PS-01, PS-03; kit rules, «Лист на пюпитре» and «Правило состояния»: «Прокрутка и полоса
    /// пьесы курсор и место не трогают»): thin, it has no page buttons and a touch only opens it; open, it shows the
    /// pages in view, and a touch near the end of its track scrolls the notes there, as its value («На экране такты …»)
    /// says; the place and the cursor stay where they were, and the cursor now out of sight has «Вернуться к курсору».
    /// A touch beside it closes it.
    private func strip(_ walk: Walk, _ name: String) throws {
        let before = try walk.until("the place chosen, the sound paused") { $0.span("sel") != nil && !$0.on("playing") }
        let strip = try walk.need(walk.element(id: "ml-strip"), "the whole-piece strip")
        let pages = walk.element(id: "ml-page")
        XCTAssertFalse(pages.exists, "thin at rest: no words and no buttons")
        let shown = strip.value as? String
        try walk.press(strip, "the thin strip")
        try walk.need(pages, "the pages in view in the open strip")
        XCTAssertEqual(strip.value as? String, shown, "the touch that opens it moves nothing")
        strip.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        try walk.see("the notes scrolled towards the piece's end") { strip.value as? String != shown }
        try walk.need(walk.button(beginning: "Вернуться к курсору"), "«Вернуться к курсору» in the strip, the cursor out of sight")
        walk.shot(name + "-strip")
        try walk.until("the place and the cursor where they were") { probe in
            probe.span("sel") == before.span("sel") && probe.int("tick") == before.int("tick")
        }
        try walk.press(walk.button(beginning: "Вернуться к курсору"), "«Вернуться к курсору»")
        try walk.see("the cursor in sight again: nothing to return to") { !walk.button(beginning: "Вернуться к курсору").exists }
        try walk.need(pages, "the strip still open after the return")
        // Beside the strip, on the top bar's paper by its way back, where a touch does nothing else.
        walk.button("Библиотека").coordinate(withNormalizedOffset: CGVector(dx: 3, dy: 0.5)).tap()
        try walk.see("the strip thin again by a touch beside it") { !pages.exists }
    }

    /// «Полстраницы вперёд» in «Ещё» (brief 4.2.4, the owner's answer 1 of 7.22): not there where no half page comes
    /// (answer 7 of 1.20: «Лентой», «Две рядом», which landscape opens at, Walk.launch); at «Целиком» off at first, on by
    /// a touch, and off again, as the rest of the walk turns whole pages; then the size the walk opened at again.
    private func halfPageSwitch(_ walk: Walk) throws {
        let half = walk.app.switches["Полстраницы вперёд"]
        try walk.press(walk.button("Лентой"), "«Листать: лентой»")
        try walk.see("no «Полстраницы вперёд» while the piece scrolls") { !half.exists }
        try walk.press(walk.button("Страницами"), "«Листать: страницами»")
        let whole = walk.button("Целиком")
        try walk.need(whole, "«Размер» while the pages turn")
        let two = walk.button("Две рядом")
        let opened = two.exists ? two : walk.button("По ширине")
        if two.exists, two.isSelected { XCTAssertFalse(half.exists, "no «Полстраницы вперёд» at «Две рядом»") }
        try walk.press(whole, "«Размер: целиком»")
        try walk.need(half, "«Полстраницы вперёд» under «Размер»")
        XCTAssertEqual(half.value as? String, "0", "off until the musician turns it on")
        try turn(walk, half, to: "1", "the half page on")
        try turn(walk, half, to: "0", "the half page off")
        try walk.press(opened, "«Размер» as the walk opened")
    }

    /// A touch of the switch, which then reads `value`. The miss says what the switch reads, where it stands and what
    /// the tree holds at its middle; with the probe's phases (a `view-` phase is «Вид страницы» told to the page, so the
    /// switch's change reached its owner) and the log's wait after the touch (a switch that moved keeps the app busy
    /// for a third of a second or more), it tells a touch that never reached the switch from one that was undone.
    private func turn(_ walk: Walk, _ half: XCUIElement, to value: String, _ what: String) throws {
        try walk.press(half, "«Полстраницы вперёд» for " + what)
        do {
            try walk.see(what) { half.value as? String == value }
        } catch {
            let frame = half.frame
            throw walk.miss("\(what): not so after 5 s; the switch reads \(half.value ?? "nothing"), enabled \(half.isEnabled), "
                + "frame \(frame), at its middle " + walk.standing(at: CGPoint(x: frame.midX, y: frame.midY)).joined(separator: " | "))
        }
    }

    /// The shelf's tempo (kit rules, «Скорость (и у нот, и у записи)»; canvas R-05): − steps to the next 5 %, and the
    /// number opens the popover with the presets, the slider and the notes' ramp; at 95 %, which no preset is, none is
    /// chosen (Andrei's answer 3 of 18.12); a preset sets the tempo and is chosen, and a touch outside closes the popover.
    private func speed(_ walk: Walk, _ name: String) throws {
        let tempo = try walk.need(walk.tempo(), "the shelf's tempo")
        let before = tempo.value as? String
        XCTAssertEqual(before, "100 %", "the piece just opened plays at its own tempo")
        tempo.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        try walk.see("a step slower by 5 %") { walk.tempo().value as? String == "95 %" }
        try walk.press(walk.tempo(), "the tempo's «Скорость»")
        try walk.need(walk.element("Ускорять по кругу"), "the ramp's switch")
        walk.shot(name + "-speed")
        let presets = ["50 %", "60 %", "70 %", "80 %", "90 %", "100 %", "110 %"]
        XCTAssertEqual(presets.filter { walk.button($0).isSelected }, [], "95 % is no preset, so none is chosen")
        try walk.press(walk.button("100 %"), "the preset «100 %»")
        try walk.see("the preset «100 %» chosen") { walk.button("100 %").isSelected }
        walk.outside()
        try walk.see("the popover closed") { !walk.element("Ускорять по кругу").exists }
        try walk.see("the preset set the tempo") { walk.tempo().value as? String == before }
    }

    /// «Ввести свой» of the speed's popover (brief 4.4.5, the owner's answer 2 of 7.22): one field for the tempo to play at. The
    /// field takes the keyboard when touched, the docked one on its digits, never the number pad's popover, whose
    /// dismiss region would swallow the next touch (iPadOS 26; the owner's choice of 2026-12-17). One beat a minute is
    /// not taken, and the field says the slowest that is; that one, typed, shows its percent, and «Играть в этом темпе»,
    /// pressed once, sets the pace, as the shelf's tempo then reads. The preset «100 %» brings the pace back for the rest.
    private func ownTempo(_ walk: Walk, _ name: String) throws {
        let before = walk.tempo().value as? String
        try walk.press(walk.tempo(), "the tempo's «Скорость»")
        try walk.press(walk.button("Ввести свой темп игры"), "«Ввести свой»")
        let field = walk.app.textFields["Темп"]
        try walk.need(field, "the tempo's field")
        XCTAssertFalse(field.value(forKey: "hasKeyboardFocus") as? Bool == true, "the field takes no keyboard by itself")
        try walk.press(field, "the tempo's field")
        do {
            try walk.see("the tempo's field takes the keyboard") { field.value(forKey: "hasKeyboardFocus") as? Bool == true }
        } catch {
            throw walk.miss("the tempo's field does not take the keyboard: \(focused(walk)) has it")
        }
        XCTAssertFalse(walk.app.otherElements["PopoverDismissRegion"].exists, "the keyboard comes docked, not as a popover")
        let play = walk.button("Играть в этом темпе")
        XCTAssertFalse(play.isEnabled, "no tempo typed, none to play at")
        field.typeText("1")
        let slow = walk.app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "меньше ")).firstMatch
        try walk.need(slow, "why one beat a minute is not taken")
        XCTAssertFalse(play.isEnabled, "a tempo slower than the pace goes is not taken")
        walk.shot(name + "-own-tempo")
        // «меньше 18: слишком медленно» names the slowest tempo taken.
        let least = slow.label.dropFirst("меньше ".count).prefix { $0.isNumber }
        field.typeText(XCUIKeyboardKey.delete.rawValue + least)
        try walk.need(walk.app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "это ")).firstMatch,
                      "the percent of the tempo typed")
        try walk.press(play, "«Играть в этом темпе»")
        try walk.see("the dialog gone") { !field.exists }
        try walk.see("the pace set by the tempo typed") { walk.tempo().value as? String != before }
        try walk.press(walk.tempo(), "the tempo's «Скорость» again")
        try walk.press(walk.button("100 %"), "the preset «100 %»")
        walk.outside()
        try walk.see("the pace back at the piece's tempo") { walk.tempo().value as? String == before }
    }

    /// «Что делает касание» from «Ещё» (brief 4.2.15, the owner's answer 10 of 7.22; B-70): the dialog over the piece
    /// with the touches that act now, each line one element, closed by «Закрыть».
    private func touchGuide(_ walk: Walk, _ name: String) throws {
        try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
        try walk.press(walk.button("Что делает касание"), "«Что делает касание» in «Ещё»")
        let line = try walk.need(walk.said("Двойное касание такта"), "the double tap's line")
        XCTAssertTrue(line.label.contains("Выбран этот такт."), "a line is one element: its name and what it does")
        XCTAssertFalse(walk.said("Касание дуги своей фразы").exists, "no line for the phrases' arcs before their stage")
        walk.shot(name + "-touches")
        try walk.press(walk.button("Закрыть"), "«Закрыть» of «Что делает касание»")
        try walk.see("the dialog gone") { !walk.said("Двойное касание такта").exists }
    }

    /// «Сведения о пьесе» from «Ещё» (Andrei, 2026-12-16): the library's dialog over the piece, with its key, metre and
    /// tempo. A title typed and
    /// «Сохранить сведения» show it in the top bar, the piece still on the screen; «Удалить пьесу…», confirmed, leaves the screen
    /// for the library without the piece (its first-launch page again, the library cleared by the walk).
    private func details(_ walk: Walk, _ name: String) throws {
        try openDetails(walk)
        try walk.need(walk.said("ля минор · 3/8"), "the key and metre, here since they left the top bar (Andrei's answer 7 of 21.12)", timeout: 10)
        walk.shot(name + "-details")
        // Pressed once the dialog stands still, in its middle, past its few words, so what is typed follows them.
        let title = walk.app.textFields["Название"]
        try walk.press(title, "the title's field")
        do {
            try walk.see("the title's field takes the keyboard") { title.value(forKey: "hasKeyboardFocus") as? Bool == true }
        } catch {
            throw walk.miss("the title's field does not take the keyboard: \(focused(walk)) has it")
        }
        title.typeText(" 2")
        try walk.press(walk.button("Сохранить сведения"), "«Сохранить сведения» of the details")
        try walk.need(walk.said("Für Elise 2"), "the new title in the top bar", timeout: 10)
        XCTAssertFalse(walk.button("Сохранить сведения").exists, "the details closed")
        try walk.need(walk.button("Библиотека"), "the piece still on the screen")
        walk.shot(name + "-retitled", settle: 2)

        try openDetails(walk)
        try walk.press(walk.button("Удалить пьесу…"), "«Удалить пьесу…»")
        try walk.need(walk.element("Удалить пьесу?"), "the confirmation of the deleting")
        try walk.press(walk.button("Удалить пьесу"), "«Удалить пьесу»")
        try walk.need(walk.element("Пять пьес, чтобы начать"), "the library without the piece", timeout: 10)
        XCTAssertFalse(walk.button(beginning: "Продолжить").exists, "the piece deleted is not offered again")
    }

    /// What has the keyboard now, for a miss to name.
    private func focused(_ walk: Walk) -> String {
        let holder = walk.app.descendants(matching: .any).matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
        return holder.exists ? "\(holder.elementType.rawValue) «\(holder.label)»" : "nothing"
    }

    private func openDetails(_ walk: Walk) throws {
        try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
        try walk.press(walk.button("Сведения о пьесе"), "«Сведения о пьесе» in «Ещё»")
        try walk.need(walk.element("Название"), "the piece's details over its screen")
    }

    private func frame(_ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let side = orientation.isLandscape ? "land" : "port"
        let walk = Walk(tag: "polka-piece-" + side, dark: false, test: self)
        walk.launch(["-ml-screens-reset"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        try walk.need(walk.button("Библиотека"), "the top bar's way back", timeout: 20)
        try walk.need(walk.element("Карта пьесы и фраз"), "the whole-piece strip")
        XCTAssertFalse(walk.element(id: "ml-place").exists, "a clean shelf with no place: no place block (PS-01)")
        try walk.need(walk.button(beginning: "Следующая фраза"), "the shelf's arrows, there in every state")
        try walk.need(walk.button("Слушать пьесу"), "Play with no place")
        // Andrei's answer 7 of 21.12: the key, metre and tempo left the top bar for «Сведения о пьесе» (`details`).
        XCTAssertFalse(walk.said("ля минор · 3/8").exists, "the top bar has the way back, the title and «Ещё» alone (PS-01, P-01)")
        XCTAssertFalse(walk.element(id: "ml-page").exists, "no page plate under the notes; the strip is thin at rest")
        walk.shot("polka-piece-" + side)
        // On the first system of the first page, in both orientations.
        walk.app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).doubleTap()
        try walk.need(walk.button("Слушать место"), "Play of the place chosen by a double tap", timeout: 6)
        try walk.need(walk.element(id: "ml-place"), "the place's block")
        try walk.need(walk.button("Снять место"), "the place's clear")
        walk.shot("polka-piece-" + side + "-place")
        XCUIDevice.shared.orientation = orientation.isLandscape ? .portrait : .landscapeLeft
        try walk.need(walk.button("Слушать место"), "the place kept through a turn")
        walk.shot("polka-piece-" + side + "-turned")
    }
}
