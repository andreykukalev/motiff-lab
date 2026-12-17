import UIKit
import XCTest

/// The recording's screen of the kit «Полка» (Workspace/PolkaRecording; version 2.0, stage 2; canvas B-145, B-118),
/// launched on a library that holds one piece that is only a recording (`-ml-screens-recording`): the piece opens from
/// the library on its screen (the top bar's «Запись», the wave, the shelf), a touch of the wave moves the sound, Play
/// plays and the sound's place moves, «Отсюда» sets the segment's start and the place block says its end is not set,
/// «Досюда» closes it and it goes round at once, «Повтор» (which waits for a whole segment) turns off and on, the speed
/// goes a step slower, Pause stops, and «Библиотека» comes back. Each asserts by the probe (`screen=recording … at= sel=
/// loop= playing= tempo= wave=`) and the screen's names. Landscape and portrait always; the dark theme, and the
/// pictures, when the pictures are asked for (SCREENS_DIR).
@MainActor
final class PolkaRecordingUITests: XCTestCase {
    func testLandscape() throws { try listen(.landscapeLeft, dark: false) }

    func testPortrait() throws { try listen(.portrait, dark: false) }

    func testDark() throws {
        try Walk.picturesAsked()
        try listen(.landscapeLeft, dark: true)
        try listen(.portrait, dark: true)
    }

    private func listen(_ orientation: UIDeviceOrientation, dark: Bool) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-recording-" + (orientation.isLandscape ? "land" : "port") + (dark ? "-dark" : ""), dark: dark, test: self)
        walk.launch(["-ml-screens-reset", "-ml-screens-recording"])
        defer { walk.app.terminate() }
        do {
            try open(walk)
            try loop(walk)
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
        XCTAssertFalse(walk.element(id: "ml-strip").exists, "no whole-piece strip on a recording")
        try walk.until("the wave drawn", timeout: 30) { $0.on("wave") && ($0.int("length") ?? 0) > 0 }
        try walk.need(walk.said("Слушать можно с любого места"), "the line under the wave")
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

        try walk.press(walk.button("Поставить начало отрезка там, где сейчас звук"), "«Отсюда»")
        try walk.until("the segment's start set, its end open") { $0["sel"]?.hasSuffix("-open") == true && $0.on("playing") }
        try walk.need(walk.said("конец ещё не задан"), "the place block of a segment with no end")
        try walk.need(walk.said("Начало стоит на"), "the line that says what «Досюда» does")
        walk.shot("recording-from-here", settle: 0)
        walk.pause(1.5)

        try walk.press(walk.button("Поставить конец отрезка там, где сейчас звук"), "«Досюда»")
        let whole = try walk.until("the segment whole and going round") { $0.span("sel") != nil && $0.on("loop") && $0.on("playing") }
        guard let segment = whole.span("sel") else { throw walk.miss("the segment in the probe") }
        try walk.until("the sound inside the segment") { probe in probe.int("at").map { segment.lowerBound <= $0 && $0 <= segment.upperBound } ?? false }
        try walk.need(walk.said("отрезок записи"), "the place block of a whole segment")
        try walk.need(walk.button("Поставить начало отрезка там, где сейчас звук"), "«Отсюда» again for the next segment")
        walk.shot("recording-segment", settle: 0)

        let again = walk.button(beginning: "Повтор")
        try walk.press(again, "«Повтор»")
        try walk.until("«Повтор» off") { !$0.on("loop") }
        try walk.press(again, "«Повтор» again")
        try walk.until("«Повтор» on") { $0.on("loop") }

        // The tempo is one adjustable element for VoiceOver (PolkaTempo): its − is at its left.
        let tempo = try walk.need(walk.tempo(), "the speed")
        tempo.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        try walk.until("a step slower") { $0.int("tempo") == 99 }

        try walk.press(walk.button("Пауза"), "Pause")
        let paused = try walk.until("the sound paused") { !$0.on("playing") }
        walk.pause(0.6)
        XCTAssertEqual(walk.probe()?.int("at"), paused.int("at"), "paused, the sound stays where it is")
        try walk.need(walk.button("Слушать место"), "Play of the segment")
        walk.shot("recording-paused")

        try walk.press(walk.button("Снять выделение"), "«Снять выделение»")
        try walk.until("no segment") { $0["sel"] == "none" }
        try walk.need(walk.button("Слушать запись"), "Play of the recording")
    }

    /// «Библиотека» brings the library back, the recording on it.
    private func leave(_ walk: Walk) throws {
        try walk.press(walk.button("Библиотека"), "«Библиотека»")
        try walk.see("the library back", timeout: 10) { !walk.element(id: "ml-wave").exists && walk.button(beginning: "Этюд на слух").exists
            || walk.button("Продолжить: Этюд на слух").exists }
        walk.shot("recording-library")
    }
}
