import UIKit
import XCTest

/// The recording's screen of the kit «Полка» (Workspace/PolkaRecording; version 2.0; canvas ZV-01…ZV-37), launched on a
/// library that holds one piece that is only a recording (`-ml-screens-recording`): the piece opens from the library on its
/// screen (the wave, its map, the bar), a touch of the wave moves the sound, Play plays and the sound's place moves, a
/// finger led sideways draws a segment that goes round, «Цикл» turns off and on, Pause stops, the cross takes the segment
/// off; the keyboard draws the wave closer and back and moves the segment's edges, for which there are no buttons; the five
/// speeds; «Звук записи», whose pitch and bass change what the probe hears; the keyboard under the wave; and the speed is
/// kept when the piece opens again. On a piece with notes and a recording (`-ml-screens-materials`): the sources in the top
/// bar open the recording inside the same piece, a page key pressed under it turns no page of the notes, and they bring the
/// notes back where they were (B-10).
/// Each asserts by the probe (`screen=recording … at= sel= loop= playing= tempo= wave= row= pitch= bass= keys=`) and the
/// screen's names. Landscape and portrait always; the dark theme, and the pictures, when the pictures are asked for
/// (SCREENS_DIR).
@MainActor
final class PolkaRecordingUITests: XCTestCase {
    func testLandscape() throws { try listen(.landscapeLeft, dark: false) }

    func testPortrait() throws { try listen(.portrait, dark: false) }

    func testDark() throws {
        try Walk.picturesAsked()
        try listen(.landscapeLeft, dark: true)
        try listen(.portrait, dark: true)
    }

    func testNotesAndRecordingLandscape() throws { try switchViews(.landscapeLeft) }

    func testNotesAndRecordingPortrait() throws { try switchViews(.portrait) }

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

    /// The piece opened from the library: the screen's parts, the wave drawn, no segment, and a touch of the wave that moves
    /// the sound.
    private func open(_ walk: Walk) throws {
        try walk.openRecording()
        try walk.need(walk.button("Библиотека"), "the top bar's way back")
        try walk.need(walk.said("Этюд на слух"), "the piece's name")
        for id in ["ml-wave", "ml-map", "ml-shelf"] { try walk.need(walk.element(id: id), id) }
        try walk.until("the wave drawn", timeout: 30) { $0.on("wave") && ($0.int("length") ?? 0) > 0 }
        XCTAssertFalse(walk.element(id: "ml-region").exists, "no segment in the middle of the bar")
        XCTAssertEqual(walk.element(id: "ml-recording-speed").value as? String, "100 %")
        walk.shot("recording-open")

        let row = try walk.need(walk.waveRow(), "the wave's first row")
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.4)).tap()
        try walk.until("the sound where the wave was touched") { ($0.int("at") ?? 0) > 1_000 && !$0.on("playing") }
    }

    /// Play, a segment drawn, «Цикл», Pause, the segment taken off.
    private func loop(_ walk: Walk) throws {
        let touched = walk.probe()?.int("at") ?? 0
        let play = walk.element(id: "ml-recording-play")
        try walk.press(play, "Play")
        try walk.until("the sound playing on from the touch") { $0.on("playing") && ($0.int("at") ?? 0) > touched + 300 }
        try walk.press(play, "Pause")
        try walk.until("the sound paused") { !$0.on("playing") }

        let segment = try walk.drawSegment()
        try walk.need(walk.element(id: "ml-region"), "the segment in the bar")
        XCTAssertEqual(play.label, "Слушать участок")
        try walk.press(play, "Play of the segment")
        try walk.until("the sound inside the segment, going round") { probe in
            probe.on("playing") && probe.on("loop") && probe.int("at").map { segment.lowerBound <= $0 && $0 <= segment.upperBound } ?? false
        }
        walk.shot("recording-segment", settle: 0)
        let again = walk.element(id: "ml-recording-loop")
        try walk.press(again, "«Цикл»")
        try walk.until("«Цикл» off") { !$0.on("loop") }
        try walk.press(again, "«Цикл» again")
        try walk.until("«Цикл» on") { $0.on("loop") }
        if walk.probe()?.on("playing") == true { try walk.press(play, "Pause") }
        let paused = try walk.until("the sound paused") { !$0.on("playing") }
        walk.pause(0.6)
        XCTAssertEqual(walk.probe()?.int("at"), paused.int("at"), "paused, the sound stays where it is")
    }

    /// The keyboard in place of two fingers and of an edge's handle: the scale and the segment's edges. The cross takes the
    /// segment off.
    private func exact(_ walk: Walk) throws {
        let before = try walk.until("a segment") { $0.span("sel") != nil }
        guard let segment = before.span("sel") else { throw walk.miss("the segment in the probe") }
        walk.app.typeKey("+", modifierFlags: .command)
        try walk.until("the wave drawn closer") { ($0.int("row") ?? 0) < (before.int("row") ?? 0) }
        walk.app.typeKey("-", modifierFlags: .command)
        try walk.until("the wave as it was") { $0.int("row") == before.int("row") }
        walk.app.typeKey(XCUIKeyboardKey.leftArrow.rawValue, modifierFlags: .option)
        try walk.until("the segment's start earlier") { probe in
            probe.span("sel").map { $0.lowerBound < segment.lowerBound && $0.upperBound == segment.upperBound } ?? false
        }
        try walk.press(walk.element(id: "ml-region-clear"), "«Снять участок»")
        try walk.until("no segment") { $0["sel"] == "none" }
        XCTAssertEqual(walk.element(id: "ml-recording-play").label, "Слушать запись")
    }

    /// The bar's speed opens the five of them; one touched is the speed and closes them.
    private func speed(_ walk: Walk, to percent: Int) throws {
        try walk.press(walk.element(id: "ml-recording-speed"), "the speed")
        try walk.press(walk.element(id: "ml-speed-\(percent)"), "the speed of \(percent) %")
        try walk.until("the speed \(percent) %") { $0.int("tempo") == percent }
        try walk.see("the speeds closed") { !walk.element(id: "ml-speed-\(percent)").exists }
    }

    /// ZV-17: «•••», «Звук записи»: the bass an octave up and the pitch change what is heard; a speed is left set for `leave`.
    private func sound(_ walk: Walk) throws {
        try speed(walk, to: 50)
        try walk.press(walk.button(beginning: "Ещё"), "«•••»")
        try walk.press(walk.element(id: "ml-recording-sound"), "«Звук записи»")
        let panel = try walk.need(walk.element(id: "ml-panel"), "«Звук записи»")
        try walk.press(walk.app.switches["Бас на октаву выше"], "«Бас на октаву выше»")
        try walk.until("the bass an octave up") { $0.int("bass") == 1 }
        walk.shot("recording-sound")
        // Each stepper is one adjustable element (PolkaTempo), its + at its right.
        let semitones = try walk.need(walk.element("Высота, полутоны"), "the semitones")
        semitones.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        try walk.until("a semitone up") { $0["pitch"] == "1/0" }
        let cents = try walk.need(walk.element("Подстройка, центы"), "the cents")
        cents.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        try walk.until("a cent down") { $0["pitch"] == "1/-1" }
        panel.swipeDown()
        try walk.press(walk.button("Закрыть панель"), "the panel's close button")
        try walk.see("the panel gone") { !walk.element(id: "ml-panel").exists }
        try speed(walk, to: 75)
        try walk.press(walk.element(id: "ml-recording-view-keys"), "«Волна и клавиши»")
        try walk.need(walk.element(id: "ml-recording-keys"), "the keyboard under the wave")
        walk.shot("recording-keys")
        try walk.press(walk.element(id: "ml-recording-view-wave"), "«Только волна»")
        try walk.see("the wave alone") { !walk.element(id: "ml-recording-keys").exists }
    }

    /// «Библиотека» brings the library back, the recording on it; opened again, it sounds at the speed left set.
    private func leave(_ walk: Walk) throws {
        try walk.press(walk.button("Библиотека"), "«Библиотека»")
        try walk.see("the library back", timeout: 10) { !walk.element(id: "ml-wave").exists && walk.button(beginning: "Этюд на слух").exists
            || walk.button("Продолжить: Этюд на слух").exists }
        walk.shot("recording-library")
        try walk.openRecording()
        try walk.until("the speed kept with the piece") { $0.int("tempo") == 75 }
        try walk.press(walk.button("Библиотека"), "«Библиотека» again")
    }

    // MARK: - Notes and a recording in one piece

    /// B-10: from the notes to the piece's recording by its row in «Ещё», back by the top bar's source picker,
    /// which stands there only while a source that is not the main one is open (Andrei's answer 7 of 21.12),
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
            XCTAssertTrue(walk.element(id: "ml-sources").exists, "the sources behind «Ноты» in the top bar")
            walk.shot("materials-notes")

            try walk.chooseRecording()
            try walk.need(walk.button("Библиотека"), "the way to the library, as on every screen of a piece")
            try walk.need(walk.element(id: "ml-wave"), "the recording's wave")
            try walk.need(walk.element(id: "ml-sources"), "the arrow on the recording's screen")
            try walk.until("the wave drawn", timeout: 30) { $0.on("wave") && ($0.int("length") ?? 0) > 0 }
            XCTAssertFalse(walk.button("Следующая страница").exists, "the notes' controls are out of reach under the recording")
            XCTAssertEqual(walk.app.buttons.matching(identifier: "ml-sources").count, 1, "one arrow: the recording's")
            try pageKeyUnderRecording(walk)
            try walk.press(walk.element(id: "ml-recording-play"), "Play of the recording")
            try walk.until("the recording playing") { $0.on("playing") }
            walk.shot("materials-recording", settle: 0)

            try walk.chooseNotes()
            let back = try walk.until("the notes back", timeout: 10) { $0.screen == "score" && $0.ready }
            try walk.see("the recording's screen gone") { !walk.element(id: "ml-wave").exists }
            XCTAssertEqual(back["scroll"], notes["scroll"], "the notes are where they were")
            XCTAssertEqual(back["across"], notes["across"], "on the page they were left at: no key turned it under the recording")
            XCTAssertEqual(back["sel"], notes["sel"])
            try walk.need(walk.button("Библиотека"), "the notes' way back")

            try walk.chooseRecording()
            try walk.press(walk.button("Библиотека"), "«Библиотека» of the recording")
            try walk.need(walk.button(beginning: "Продолжить"), "the library, the piece left from its recording", timeout: 10)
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
        try walk.need(walk.element("Сохранено"), "that they are saved", timeout: 10)
        try walk.press(walk.button("Закрыть"), "the details' ×")
        try walk.see("the details closed", timeout: 10) { !walk.element("Сохранено").exists }
        walk.app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        walk.pause(1)
        try walk.need(walk.element(id: "ml-wave"), "the recording still on the screen")
    }
}
