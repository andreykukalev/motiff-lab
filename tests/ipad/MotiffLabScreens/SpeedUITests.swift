import UIKit
import XCTest

/// The interface's speed against docs/performance.md's budgets; how to run it and read it: docs/performance-baseline.md.
/// Each test times one kind of action on 1.19's screens `Speed.repetitions` times, in landscape, and prints a SPEED line
/// per action (Speed.swift); what the app gives a test no way to time is a SPEED-GAP line, to be marked in the app in stage
/// 1 of 2.0. Over a budget fails a test only with SPEED_ENFORCE. Runs in the `Screens` scheme only when the runner has
/// SPEED_TEST (TEST_RUNNER_SPEED_TEST=1, the iPad workflow's `speed_test`). The journeys are thin and go with the old
/// interface; the harness stays for 2.0's.
@MainActor
final class SpeedUITests: XCTestCase {
    /// More than 200 pieces in the library (docs/performance.md, the search's budget): these and the one opened.
    private static let copies = 200
    private static let library = "library\(copies + 1)"

    /// A panel of 1.19's score: where the tap that opens it lands (found, with what must come first, before the tap is
    /// timed), what shows it open with its content, and how it is put away.
    private struct Panel {
        let name: String
        let open: @MainActor (Walk) throws -> CGRect
        let content: @MainActor (Walk) -> XCUIElement
        let close: @MainActor (Walk) throws -> Void
    }

    private static let panels: [Panel] = [
        Panel(name: "more", open: { try $0.settled($0.more, "More in the bar") }, content: { $0.button("Все настройки") },
              close: { try $0.dismissPopover() }),
        Panel(name: "view", open: { try $0.settled($0.viewButton, "«Вид» in the bar") }, content: { $0.app.staticTexts["Вид страницы"] },
              close: { try $0.dismissPopover() }),
        Panel(name: "mode", open: { try $0.settled($0.modeButton, "the mode in the bar") }, content: { $0.button(id: "ml-mode-select") },
              close: { try $0.dismissPopover() }),
        Panel(name: "settings", open: { try $0.settingsRow() }, content: { $0.app.otherElements["ml-settings-pane"] },
              close: { try $0.closeSettings() }),
        Panel(name: "library", open: { try $0.settled($0.button("Библиотека"), "«Библиотека» in the bar") }, content: { $0.librarySearch },
              close: { try $0.closeLibrary() }),
        // The facts of the phrase selected are Insights' content: a fact's «Попробовать».
        Panel(name: "insights", open: { try $0.insightsButton() }, content: { $0.button("Попробовать") },
              close: { try $0.closeInsights() }),
    ]

    /// A piece opened from the library's panel until its notes are drawn and ready (the probe's `ready`, which comes after
    /// the notes show: an upper bound), and the panel itself, in a library of 201 pieces.
    func testOpenFromLibrary() throws {
        try session { walk in
            try walk.openLibrary(of: Self.copies)
            let bar = walk.button("Библиотека")
            Speed.floor("score", bar)
            var panel: [Double] = []
            let opened = try Speed.samples("open-piece") { _ in
                let opener = try walk.settled(bar, "«Библиотека» in the bar")
                if let shown = Speed.tap(opener, in: walk.app, until: { walk.librarySearch.exists }) { panel.append(shown) }
                let line = try walk.libraryLine()
                let before = walk.probe()?.int("piece")
                let time = Speed.tap(line, in: walk.app, timeout: 30) {
                    walk.probe().map { $0.int("piece") != before && $0.screen == "score" && $0.ready } ?? false
                }
                walk.pause(1)
                return time
            }
            Speed.report("panel.\(Self.library)", .panel, panel, by: "test")
            Speed.report("open-piece.\(Self.library)", .openPiece, opened, by: "test")
        }
    }

    /// The library's panel of 201 pieces flicked up and back.
    func testLibraryScroll() throws {
        try session { walk in
            try walk.openLibrary(of: Self.copies)
            try walk.libraryPanel()
            let search = walk.librarySearch.frame
            let window = walk.app.windows.firstMatch.frame
            let x = (search.midX - window.minX) / window.width
            let low = CGVector(dx: x, dy: 0.85), high = CGVector(dx: x, dy: 0.3)
            Speed.hitches("library-scroll.\(Self.library)", in: self,
                          motion: { Speed.flick(in: walk.app, from: low, to: high) },
                          back: { Speed.flick(in: walk.app, from: high, to: low) })
        }
    }

    /// The library's search in a library of 201 pieces: each key until the field shows it, a key that finds nothing until
    /// the panel says so, and the search cleared until the pieces are back.
    func testLibrarySearch() throws {
        try session { walk in
            try walk.openLibrary(of: Self.copies)
            try walk.libraryPanel()
            let field = walk.librarySearch
            Speed.floor("library", field)
            let nothing = walk.app.staticTexts["Ничего не нашлось."]
            var keys: [Double] = []
            let cleared = try Speed.samples("library-search-clear") { _ in
                try walk.press(field, "the library's search")
                var typed = ""
                for key in "elise" {
                    typed.append(key)
                    let shown = typed
                    if let time = Speed.time({ field.typeText(String(key)) }, until: { (field.value as? String) == shown }) { keys.append(time) }
                }
                if let time = Speed.time({ field.typeText("q") }, until: { nothing.exists }) { keys.append(time) }
                let clear = try walk.settled(walk.button("Очистить поиск"), "«Очистить поиск»")
                return Speed.tap(clear, in: walk.app) { !nothing.exists }
            }
            Speed.report("library-search.\(Self.library)", .search, keys, by: "test")
            Speed.report("library-search-clear.\(Self.library)", .tap, cleared, by: "test")
        }
    }

    /// The notes as one continuous document («Лентой»), flicked up and back.
    func testScoreScroll() throws {
        try session(.example) { walk in
            try walk.openView()
            try walk.press(walk.option("Лентой", of: "Листание", at: 1), "«Лентой» in «Вид страницы»")
            try walk.dismissPopover()
            try walk.until("the notes as one document", timeout: 30) { $0.screen == "score" && $0.ready }
            let low = CGVector(dx: 0.5, dy: 0.75), high = CGVector(dx: 0.5, dy: 0.3)
            // A flick that moved nothing would time no scrolling.
            let before = walk.probe()?.int("scroll")
            Speed.flick(in: walk.app, from: low, to: high)
            try walk.until("the notes scrolled by a flick") { $0.int("scroll") != before }
            Speed.flick(in: walk.app, from: high, to: low)
            Speed.hitches("score-scroll", in: self,
                          motion: { Speed.flick(in: walk.app, from: low, to: high) },
                          back: { Speed.flick(in: walk.app, from: high, to: low) })
            Speed.gap("score-scroll.120hz", .scroll, "120 frames a second on ProMotion: the simulator has none, the iPad's own")
        }
    }

    /// The notes turned a view on by a flick («По страницам», the default) and back: the turn's hitches.
    func testPageTurn() throws {
        try session(.example) { walk in
            let right = CGVector(dx: 0.8, dy: 0.5), left = CGVector(dx: 0.2, dy: 0.5)
            Speed.hitches("page-turn", in: self,
                          motion: { Speed.flick(in: walk.app, from: right, to: left) },
                          back: { Speed.flick(in: walk.app, from: left, to: right) })
            Speed.gap("page-turn", .pageTurn, "the view of the notes in view is not in the probe: a signpost from the turn to the next view drawn")
        }
    }

    /// The panels of the score's bar, from the tap to their content. A panel that does not open is written down and the
    /// app launched again for the next.
    func testPanels() throws {
        try session(.example) { walk in
            Speed.floor("score", walk.more)
            Speed.tapFloor("score", at: Walk.outsidePopover, in: walk.app)
            for panel in Self.panels {
                var times: [Double] = []
                do {
                    times = try Speed.samples("panel.\(panel.name)") { _ in
                        let opener = try panel.open(walk)
                        let content = panel.content(walk)
                        let time = Speed.tap(opener, in: walk.app, timeout: 20) { content.exists }
                        try panel.close(walk)
                        walk.pause(0.5)
                        return time
                    }
                } catch {
                    print("SPEED-MISS panel.\(panel.name): \(error)")
                    walk.state = nil
                    try walk.arrive(at: .example)
                }
                Speed.report("panel.\(panel.name)", .panel, times, by: "test")
            }
            Speed.gap("panel.first-frame", .panel, "a panel's first frame: XCTest sees it once its content is in the accessibility tree; a signpost from the tap to the first frame")
            Speed.gap("tap", .tap, "a visible answer within 100 ms is finer than a test's query (SPEED-FLOOR): a signpost from the touch to the frame that answers it")
        }
    }

    /// PDF | Notes on a piece with both, by the app's own clock (the probe's phases, as SwitchUITests reads them): shown,
    /// and live.
    func testViewSwitch() throws {
        try session(.notesAndPdf) { walk in
            Speed.floor("notes", walk.pdfSwitch)
            var shown: [String: [Double]] = [:]
            var live: [String: [Double]] = [:]
            for _ in 1...Speed.repetitions {
                for (way, screen, control) in [("pdf", "pdf", walk.pdfSwitch), ("notes", "score", walk.notesSwitch)] {
                    var landed: Probe?
                    let frame = try walk.settled(control, "\(way) in the switch")
                    _ = Speed.tap(frame, in: walk.app, timeout: 30) {
                        landed = walk.probe()
                        return landed.map { $0.screen == screen && $0.ready } ?? false
                    }
                    guard let times = landed?.switchTimes, landed?.screen == screen else {
                        print("SPEED-MISS view-switch.\(way): \(landed?.line ?? "no probe")")
                        continue
                    }
                    shown[way, default: []].append(times.shown * 1000)
                    live[way, default: []].append(times.live * 1000)
                    walk.pause(1)
                }
            }
            for way in ["pdf", "notes"] {
                Speed.report("view-switch.\(way).shown", .viewShown, shown[way] ?? [], by: "app")
                Speed.report("view-switch.\(way).live", .viewLive, live[way] ?? [], by: "app")
            }
        }
    }

    /// The iPad turned to portrait and back, until the screen is laid out for it.
    func testRotation() throws {
        try session(.example) { walk in
            let strip = try walk.need(walk.app.otherElements["ml-top-strip"], "the top strip")
            var turns: [Double] = []
            for _ in 1...Speed.repetitions {
                for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                    if let time = rotate(walk, to: orientation, strip: strip) {
                        turns.append(time)
                    } else {
                        print("SPEED-MISS rotation to \(orientation.isLandscape ? "landscape" : "portrait")")
                    }
                    walk.pause(1)
                }
            }
            Speed.report("rotation", .rotation, turns, by: "test")
            Speed.gap("rotation.blank-frame", .rotation, "no blank frame while the layout changes: a signpost or a frame watch in the app")
        }
    }

    /// The pill's Play until the probe says it plays, and its Pause until it stops.
    func testPlay() throws {
        try session(.example) { walk in
            try walk.until("the sound loaded", timeout: 30) { $0.on("sound") }
            let play = walk.button(beginning: "Играть с")
            let pause = walk.button(beginning: "Пауза ·")
            Speed.floor("score", play)
            var paused: [Double] = []
            let started = try Speed.samples("play") { _ in
                let start = try walk.settled(play, "the pill's Play")
                let playing = Speed.tap(start, in: walk.app) { walk.probe()?.playing == true }
                walk.pause(1)
                let stop = try walk.settled(pause, "the pill's Pause")
                if let stopped = Speed.tap(stop, in: walk.app, until: { walk.probe()?.playing == false }) { paused.append(stopped) }
                walk.pause(0.5)
                return playing
            }
            Speed.report("play.state", .play, started, by: "test")
            Speed.report("pause", .tap, paused, by: "test")
            Speed.gap("play.sound", .play, "the first sound is not in the probe: a signpost at the audio engine's first buffer played")
        }
    }

    // MARK: - Helpers

    /// The app driven in landscape and light from `start` (nil: the test launches it itself), put away after `body`.
    private func session(_ start: Walk.Start? = nil, _ body: (Walk) throws -> Void) throws {
        try Speed.asked()
        continueAfterFailure = true
        XCUIDevice.shared.orientation = .landscapeLeft
        let walk = Walk(tag: "speed", dark: false, test: self)
        defer {
            walk.app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }
        if let start { try walk.arrive(at: start) }
        try body(walk)
    }

    /// The iPad turned to `orientation`, until the window has turned, the top strip is laid out again for it, and the
    /// probe says the notes are ready.
    private func rotate(_ walk: Walk, to orientation: UIDeviceOrientation, strip: XCUIElement) -> Double? {
        let window = walk.app.windows.firstMatch
        let before = strip.frame.width
        return Speed.time({ XCUIDevice.shared.orientation = orientation }, until: {
            let turned = window.frame
            return (turned.width > turned.height) == orientation.isLandscape
                && abs(strip.frame.width - before) > 1
                && walk.probe()?.ready == true
        })
    }
}
