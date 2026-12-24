import UIKit
import XCTest

/// The recording's screen of the kit «Полка» (Workspace/PolkaRecording; version 2.0, stage 2; canvas B-145, B-118),
/// launched on a library that holds one piece that is only a recording (`-ml-screens-recording`): the piece opens from
/// the library on its screen (the top bar's «Запись», the wave, the shelf), a touch of the wave moves the sound, Play
/// plays and the sound's place moves, «Отсюда» sets the segment's start and the place block says its end is not set,
/// «Досюда» closes it and it goes round at once, «Повтор» (which waits for a whole segment) turns off and on, the speed
/// goes a step of 5 % slower, Pause stops; the wave is stretched by its button, a segment set in it has its two cards and each
/// «Чуть раньше» or «Чуть позже» moves its edge a tenth of a second, «Вся запись» brings the rows back (B-146); the speed's
/// number opens its popover, whose presets set the speed (R-05); «Звук» opens «Звук записи», whose pitch and pause
/// change what the probe hears, «Сбросить» takes the pitch back alone and «Вернуть как в записи» all, and a speed left
/// set is there when the piece opens again (B-147); and «Библиотека»
/// comes back. On a piece with notes and a recording (`-ml-screens-materials`): the materials button of the notes' top
/// bar opens the recording inside the same piece, a page key pressed under it turns no page of the notes, «К нотам»
/// and the menu bring the notes back where they were (B-10).
/// Each asserts by the probe (`screen=recording … at= sel= loop= playing= tempo= wave= zoom= pause= pitch=`) and the
/// screen's names. Landscape and portrait always; the dark theme, and the pictures, when the pictures are asked for
/// (SCREENS_DIR).
@MainActor
final class PolkaRecordingUITests: XCTestCase {
    func off_testLandscape() throws { try listen(.landscapeLeft, dark: false) }

    func off_testPortrait() throws { try listen(.portrait, dark: false) }

    func off_testDark() throws {
        try Walk.picturesAsked()
        try listen(.landscapeLeft, dark: true)
        try listen(.portrait, dark: true)
    }

    func off_testNotesAndRecordingLandscape() throws { try switchViews(.landscapeLeft) }

    func off_testNotesAndRecordingPortrait() throws { try switchViews(.portrait) }

    private func listen(_ orientation: UIDeviceOrientation, dark: Bool) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-recording-" + (orientation.isLandscape ? "land" : "port") + (dark ? "-dark" : ""), dark: dark, test: self)
        walk.launch(["-ml-screens-reset", "-ml-screens-recording"])
        defer { walk.app.terminate() }
        do {
            try open(walk)
            try loop(walk)
            try exact(walk)
            try sound(walk)
            try leave(walk)
        } catch {
            walk.failed("recording")
            throw error
        }
    }

    /// The piece opened from the library: the frame's parts, the wave drawn, what waits for a segment, and a touch of the
    /// wave that moves the sound.
    private func open(_ walk: Walk) throws {
        try walk.openRecording()
        try walk.need(walk.button("Библиотека"), "the top bar's way back")
        let titled = NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Запись", "Этюд на слух")
        try walk.need(walk.app.descendants(matching: .any).matching(titled).firstMatch, "the top bar's «Запись» with the title")
        try walk.need(walk.element(id: "ml-wave"), "the wave")
        try walk.need(walk.element(id: "ml-shelf"), "the shelf")
        // The arrows go between the saved segments (Andrei's answer 4 of 21.12): there with none saved, and say so.
        try walk.need(walk.button("Предыдущий отрезок. Сохранённых отрезков нет"), "the arrow to the saved segment before")
        try walk.need(walk.button("Следующий отрезок. Сохранённых отрезков нет"), "the arrow to the next saved segment")
        let strip = try walk.need(walk.element(id: "ml-strip"), "the whole recording's strip, thin (R-01)")
        XCTAssertEqual(strip.label, "Вся запись")
        try walk.until("the wave drawn", timeout: 30) { $0.on("wave") && ($0.int("length") ?? 0) > 0 }
        try walk.need(walk.said("Слушать можно с любого места"), "the line under the wave")
        try walk.need(walk.said("Отрезок не задан"), "no segment in the middle of the shelf")
        XCTAssertFalse(walk.button(beginning: "Повтор").isEnabled, "«Повтор» waits for a whole segment")
        XCTAssertEqual(walk.tempo().value as? String, "100 %")
        walk.shot("recording-open")

        let row = try walk.need(walk.waveRow(), "the wave's first row")
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.4)).tap()
        try walk.until("the sound where the wave was touched") { ($0.int("at") ?? 0) > 2_000 && !$0.on("playing") }
    }

    /// Play, «Отсюда», «Досюда», «Повтор», slower, Pause.
    private func loop(_ walk: Walk) throws {
        let touched = walk.probe()?.int("at") ?? 0
        try walk.press(walk.button("Слушать запись"), "Play")
        try walk.until("the sound playing on from the touch") { $0.on("playing") && ($0.int("at") ?? 0) > touched + 300 }

        try walk.press(walk.button("Отсюда"), "«Отсюда»")
        try walk.until("the segment's start set, its end open") { $0["sel"]?.hasSuffix("-open") == true && $0.on("playing") }
        try walk.need(walk.said("конец не задан"), "the place block of a segment with no end")
        try walk.need(walk.said("Начало стоит на"), "the line that says what «Досюда» does")
        walk.shot("recording-from-here", settle: 0)
        walk.pause(1.5)

        try walk.press(walk.button("Досюда"), "«Досюда»")
        let whole = try walk.until("the segment whole and going round") { $0.span("sel") != nil && $0.on("loop") && $0.on("playing") }
        guard let segment = whole.span("sel") else { throw walk.miss("the segment in the probe") }
        try walk.until("the sound inside the segment") { probe in probe.int("at").map { segment.lowerBound <= $0 && $0 <= segment.upperBound } ?? false }
        try walk.need(walk.said("отрезок записи"), "the place block of a whole segment")
        try walk.need(walk.button("Отсюда"), "«Отсюда» again for the next segment")
        walk.shot("recording-segment", settle: 0)

        let again = walk.button(beginning: "Повтор")
        try walk.press(again, "«Повтор»")
        try walk.until("«Повтор» off") { !$0.on("loop") }
        try walk.press(again, "«Повтор» again")
        try walk.until("«Повтор» on") { $0.on("loop") }

        // The speed is one adjustable element for VoiceOver (PolkaTempo): its − is at its left, a step of 5 %.
        let tempo = try walk.need(walk.tempo(), "the speed")
        tempo.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        try walk.until("a step slower by 5 %") { $0.int("tempo") == 95 }

        try walk.press(walk.button("Пауза"), "Pause")
        let paused = try walk.until("the sound paused") { !$0.on("playing") }
        walk.pause(0.6)
        XCTAssertEqual(walk.probe()?.int("at"), paused.int("at"), "paused, the sound stays where it is")
        try walk.need(walk.button("Слушать место"), "Play of the segment")
        walk.shot("recording-paused")

        try walk.press(walk.button("Снять место"), "«Снять место»")
        try walk.until("no segment") { $0["sel"] == "none" }
        try walk.need(walk.button("Слушать запись"), "Play of the recording")
    }

    /// B-146: the wave stretched by its button, a segment set in the row drawn close, its edges moved by their cards,
    /// and the whole recording back. The sound stands (paused) all the way.
    private func exact(_ walk: Walk) throws {
        try walk.press(walk.button("Растянуть запись"), "«Растянуть запись»")
        try walk.until("the wave drawn close") { ($0.int("zoom") ?? 0) > 0 }
        try walk.need(walk.said("записи. Растянуть можно двумя пальцами или кнопками."), "the line that says how much is on the screen")
        try walk.need(walk.wholeRecording(), "«Вся запись»")
        let row = try walk.need(walk.closeRow(), "the row drawn close")

        try touch(walk, row, at: 0.3)
        try walk.press(walk.button("Отсюда"), "«Отсюда» in the row drawn close")
        try touch(walk, row, at: 0.6)
        try walk.press(walk.button("Досюда"), "«Досюда» in the row drawn close")
        let set = try walk.until("a whole segment in the row drawn close") { $0.span("sel") != nil }
        guard let before = set.span("sel") else { throw walk.miss("the segment in the probe") }
        try walk.need(walk.element(id: "ml-recording-edge-start"), "the card of the segment's start")
        try walk.need(walk.element(id: "ml-recording-edge-end"), "the card of the segment's end")
        try walk.need(walk.said("Каждое касание сдвигает границу на десятую долю секунды"), "what a press of a card's button does")

        try walk.press(walk.button("Начало отрезка: Чуть позже"), "«Чуть позже» of the start")
        try walk.until("the start a tenth of a second later") { $0.span("sel") == (before.lowerBound + 100)..<before.upperBound }
        try walk.press(walk.button("Конец отрезка: Чуть раньше"), "«Чуть раньше» of the end")
        try walk.until("the end a tenth of a second earlier") { $0.span("sel") == (before.lowerBound + 100)..<(before.upperBound - 100) }
        walk.shot("recording-close")

        try walk.press(walk.button("Растянуть запись"), "«Растянуть запись» again")
        let closer = try walk.until("a step closer") { probe in probe.int("zoom").map { $0 > 0 && $0 < (set.int("zoom") ?? 0) } ?? false }
        try walk.press(walk.button("Показать больше записи"), "«Показать больше записи»")
        try walk.until("a step back") { ($0.int("zoom") ?? 0) > (closer.int("zoom") ?? 0) }
        try walk.press(walk.wholeRecording(), "«Вся запись»")
        try walk.until("the whole recording in rows again") { $0.int("zoom") == 0 }
        try walk.need(walk.waveRow(), "the wave's first row")
        XCTAssertFalse(walk.element(id: "ml-recording-edge-start").exists, "the cards are the row drawn close's")
        XCTAssertFalse(walk.button("Показать больше записи").isEnabled, "nothing more to show of a whole recording")
    }

    /// A touch of the row drawn close at `across` of its width, which puts the sound there: the miss names the row's
    /// frame and the window's, for a touch that moved nothing.
    private func touch(_ walk: Walk, _ row: XCUIElement, at across: CGFloat) throws {
        let before = walk.probe()?.int("at")
        // By points from the element's top, not by a share of its height: 80 pt down is in the row's bars whether the
        // element has the row's own frame (the bars from its top, 250 pt high as B-146 draws them, 104 pt where the room
        // is short) or the whole wave's, as it had (run 50052373296: 1044 pt high in portrait, the bars under 60 pt of
        // headroom).
        row.coordinate(withNormalizedOffset: CGVector(dx: across, dy: 0)).withOffset(CGVector(dx: 0, dy: 80)).tap()
        let frames = "row \(row.frame) in window \(walk.app.windows.firstMatch.frame)"
        try walk.until("the sound where the row drawn close was touched at \(across) (\(frames))") { $0.int("at") != before && !$0.on("playing") }
    }

    /// The speed's number opens its popover, as the notes' (kit rules, «Скорость (и у нот, и у записи)»; canvas R-05),
    /// with the hint that the pitch stays; a preset sets the speed, and a touch outside closes the popover.
    private func speed(_ walk: Walk, to percent: Int) throws {
        try walk.press(walk.tempo(), "the speed's number")
        try walk.need(walk.said("Высота звука не меняется"), "the speed's popover with its hint")
        try walk.press(walk.button("\(percent) %"), "the preset «\(percent) %»")
        try walk.until("the speed \(percent) %") { $0.int("tempo") == percent }
        walk.outside()
        try walk.see("the popover closed") { !walk.said("Высота звука не меняется").exists }
    }

    /// B-147: «Звук» opens «Звук записи»; a speed set on the shelf, a pause between laps and the pitch change what is
    /// heard; «Сбросить» takes back the pitch alone, «Вернуть как в записи» all; a speed is left set for `leave`.
    private func sound(_ walk: Walk) throws {
        try speed(walk, to: 70)
        try walk.press(walk.element(id: "ml-recording-sound"), "«Звук»")
        let panel = try walk.need(walk.element(id: "ml-panel"), "«Звук записи»")
        // What the pause is for is its heading's footnote, folded into an (i) and read by VoiceOver as the heading's hint
        // (kit rules, «Весь холст в виде «Лист на пюпитре»», 21.12), which XCTest cannot read: the heading is looked for,
        // in either case, as it is drawn in capitals.
        let heading = NSPredicate(format: "label ==[c] %@", "Пауза между повторами")
        try walk.need(walk.app.staticTexts.matching(heading).firstMatch, "the heading of the pause between laps")
        try walk.press(walk.button("2 с"), "a pause of two seconds")
        try walk.until("the pause between laps set") { $0.int("pause") == 2_000 }
        walk.shot("recording-sound")

        // The pitch is at the panel's foot; each stepper is one adjustable element (PolkaTempo), its + at its right.
        panel.swipeUp()
        let semitones = try walk.need(walk.element("Сдвиг на полутоны"), "the semitones")
        semitones.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        try walk.until("a semitone up") { $0["pitch"] == "1/0" }
        let cents = try walk.need(walk.element("Подстройка"), "the cents")
        cents.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        try walk.until("a cent down") { $0["pitch"] == "1/-1" }
        try walk.press(walk.button("Сбросить высоту: вернуть её как в записи"), "«Сбросить»")
        let reset = try walk.until("the pitch the recording's own") { $0["pitch"] == "0/0" }
        XCTAssertEqual(reset.int("tempo"), 70, "«Сбросить» keeps the speed")
        XCTAssertEqual(reset.int("pause"), 2_000, "and the pause")

        try walk.press(walk.button("Вернуть как в записи"), "«Вернуть как в записи»")
        try walk.until("the sound as recorded") { $0.int("tempo") == 100 && $0.int("pause") == 0 && $0["pitch"] == "0/0" }
        XCTAssertFalse(walk.button("Вернуть как в записи").isEnabled, "nothing to take back")
        panel.swipeDown()
        try walk.press(walk.button("Закрыть панель"), "the panel's close button")
        try walk.see("the panel gone") { !walk.element(id: "ml-panel").exists }
        try speed(walk, to: 80)
    }

    /// «Библиотека» brings the library back, the recording on it; opened again, it sounds at the speed left set.
    private func leave(_ walk: Walk) throws {
        try walk.press(walk.button("Библиотека"), "«Библиотека»")
        try walk.see("the library back", timeout: 10) { !walk.element(id: "ml-wave").exists && walk.button(beginning: "Этюд на слух").exists
            || walk.button("Продолжить: Этюд на слух").exists }
        walk.shot("recording-library")
        try walk.openRecording()
        try walk.until("the speed kept with the piece") { $0.int("tempo") == 80 }
        try walk.press(walk.button("Библиотека"), "«Библиотека» again")
    }

    // MARK: - Notes and a recording in one piece

    /// B-10: from the notes to the piece's recording by its row in «Ещё», back by «К нотам» and by the top bar's source
    /// picker, which stands there only while a source that is not the main one is open (Andrei's answer 7 of 21.12),
    /// the notes where they were each time.
    private func switchViews(_ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-materials-" + (orientation.isLandscape ? "land" : "port"), dark: false, test: self)
        walk.launch(["-ml-screens-reset", "-ml-screens-materials"])
        defer { walk.app.terminate() }
        do {
            try walk.openNotesWithRecording()
            let notes = try walk.until("the notes' place") { $0.screen == "score" && $0.ready }
            XCTAssertFalse(walk.element(id: "ml-materials").exists, "no source picker in the top bar while the notes, the main source, are open")
            walk.shot("materials-notes")

            try walk.chooseRecording()
            try walk.need(walk.button("К нотам"), "the way back to the notes")
            try walk.need(walk.element(id: "ml-wave"), "the recording's wave")
            try walk.need(walk.element(id: "ml-materials"), "the materials button on the recording's screen")
            try walk.until("the wave drawn", timeout: 30) { $0.on("wave") && ($0.int("length") ?? 0) > 0 }
            XCTAssertFalse(walk.button("Следующая страница").exists, "the notes' controls are out of reach under the recording")
            XCTAssertEqual(walk.app.buttons.matching(identifier: "ml-materials").count, 1, "one materials button: the recording's")
            try pageKeyUnderRecording(walk)
            try walk.press(walk.button("Слушать запись"), "Play of the recording")
            try walk.until("the recording playing") { $0.on("playing") }
            walk.shot("materials-recording", settle: 0)

            try walk.press(walk.button("К нотам"), "«К нотам»")
            let back = try walk.until("the notes back", timeout: 10) { $0.screen == "score" && $0.ready }
            try walk.see("the recording's screen gone") { !walk.element(id: "ml-wave").exists }
            XCTAssertEqual(back["scroll"], notes["scroll"], "the notes are where they were")
            XCTAssertEqual(back["across"], notes["across"], "on the page they were left at: no key turned it under the recording")
            XCTAssertEqual(back["sel"], notes["sel"])
            try walk.need(walk.button("Библиотека"), "the notes' way back")

            try walk.chooseRecording()
            try walk.press(walk.element(id: "ml-materials"), "the materials button on the recording's screen")
            try walk.press(walk.element(id: "ml-materials-notes"), "the notes in the materials' menu")
            try walk.until("the notes back by the menu", timeout: 10) { $0.screen == "score" && $0.ready }
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
        } catch {
            walk.failed("materials")
            throw error
        }
    }

    /// E-recscreen-24: while the recording covers the notes, a field of «Сведения о пьесе» (from the recording's «Ещё»)
    /// takes the keyboard and lets it go, which asks the notes' page to take the page-turn keys again
    /// (`ScoreController.focusPage`); the right arrow, a pedal's key, then turns no page of the notes. `switchViews`
    /// compares the notes' place once they are back.
    private func pageKeyUnderRecording(_ walk: Walk) throws {
        try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё» of the recording")
        try walk.press(walk.button("Сведения о пьесе"), "«Сведения о пьесе» in «Ещё»")
        try walk.need(walk.element("Название"), "the piece's details over the recording")
        let title = walk.app.textFields["Название"]
        try walk.press(title, "the title's field")
        try walk.see("the title's field takes the keyboard") { title.value(forKey: "hasKeyboardFocus") as? Bool == true }
        try walk.press(walk.button("Сохранить сведения"), "«Сохранить сведения» of the details")
        try walk.see("the details closed", timeout: 10) { !walk.button("Сохранить сведения").exists }
        walk.app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        walk.pause(1)
        try walk.need(walk.element(id: "ml-wave"), "the recording still on the screen")
    }
}
