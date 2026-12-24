import UIKit
import XCTest

/// The interface's speed against docs/performance.md's budgets on the screens of «Полка» (version 2.0, stages 1 and 2); how to
/// run it and read it: docs/performance-baseline.md. Each test times one kind of action `Speed.repetitions` times by the
/// app's own clock, the intervals it marks (Platform/PolkaSpeed.swift), which XCTest records and
/// tests/ipad/speed-hitches.awk judges, so no number holds XCTest's own making of a tap; scrolling by its hitches. What the
/// simulator or the app cannot time is a SPEED-GAP line. Runs in the `Screens` scheme only when the runner has SPEED_TEST
/// (TEST_RUNNER_SPEED_TEST=1, the iPad workflow's `speed_test`); the walk skips it.
@MainActor
final class SpeedUITests: XCTestCase {
    /// More than 200 pieces in the library (docs/performance.md, the search's budget).
    private static let copies = 201
    private static let library = "library\(copies)"

    // MARK: - The library

    /// A piece of the library opened until its first pages are drawn (`open-piece`), then «Библиотека» until the library's
    /// first frame (`library.first-frame`); a piece further down «Все пьесы» each time.
    func testOpenFromLibrary() throws {
        try library { walk in
            var turn = 0
            var before: Int?
            let marks = [SpeedMark(action: "open-piece.\(Self.library)", signpost: "open-piece", budget: .openPiece),
                         SpeedMark(action: "library.first-frame.\(Self.library)", signpost: "library.first-frame", budget: .tap)]
            Speed.signposts(marks, in: self, timeout: 60, act: {
                turn += 1
                before = walk.probe()?.int("piece")
                walk.row(turn % 8).tap()
                _ = Speed.wait(since: Speed.now(), timeout: 60) {
                    walk.probe().map { $0.screen == "score" && $0.ready && $0.int("piece") != before } ?? false
                }
                // Where the opening's time went, in milliseconds since the tap (ProbeCounts' phases).
                if let probe = walk.probe() {
                    print("SPEED-PHASES open-piece \(probe["phases"] ?? "-") stall=\(probe["stall"] ?? "-") served=\(probe["served"] ?? "-")")
                }
                walk.button("Библиотека").tap()
            }, until: {
                walk.element(id: "ml-library-sections").exists
            }, back: {
                walk.button(beginning: "Все пьесы").tap()
                _ = walk.element(id: "ml-library-list").waitForExistence(timeout: 10)
            })
        }
    }

    /// The library's search, a key at a time: «e», which every piece holds, until the list says how many it found, then
    /// the key taken back (`library-search`).
    func testLibrarySearch() throws {
        try library { walk in
            let field = walk.app.textFields["Название, композитор, тег"]
            try walk.press(field, "the library's search")
            let found = walk.said("\(Self.copies) из \(Self.copies).")
            Speed.signposts([SpeedMark(action: "library-search.\(Self.library)", signpost: "library-search", budget: .search)],
                            in: self, act: {
                field.typeText("e")
            }, until: {
                found.exists
            }, back: {
                field.typeText(XCUIKeyboardKey.delete.rawValue)
                _ = Speed.wait(since: Speed.now()) { !found.exists }
                walk.pause(0.5)
            })
        }
    }

    /// The library's list of 201 pieces flicked up and back.
    func testLibraryScroll() throws {
        try library { walk in
            let low = CGVector(dx: 0.6, dy: 0.85), high = CGVector(dx: 0.6, dy: 0.3)
            Speed.hitches("library-scroll.\(Self.library)", in: self,
                          motion: { Speed.flick(in: walk.app, from: low, to: high) },
                          back: { Speed.flick(in: walk.app, from: high, to: low) })
        }
    }

    // MARK: - The piece screen

    /// A tap on the notes, which puts the sound's start there (`tap`), until the frame that draws it.
    func testTap() throws {
        try piece { walk in
            // On the first system of the first page, as PolkaPieceUITests chooses a bar there.
            let notes = walk.app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25))
            Speed.signposts([SpeedMark(action: "tap.notes", signpost: "tap", budget: .tap)], in: self, settle: 0.5, act: {
                notes.tap()
            }, until: { true }, back: { walk.pause(0.5) })
        }
    }

    /// The speed's popover opened from the shelf's tempo until its first frame (`speed-popover.first-frame`) with its
    /// content, in landscape.
    func testSpeedPopoverLandscape() throws {
        try piece { walk in try speedPopover(walk, "speed-popover.land") }
    }

    /// The speed's popover in portrait.
    func testSpeedPopoverPortrait() throws {
        try piece(.portrait) { walk in try speedPopover(walk, "speed-popover.port") }
    }

    /// «Ещё» at the top bar's end until its popover's first frame (`panel.first-frame`), «Лентой» in it.
    func testMore() throws {
        try piece { walk in
            let more = walk.button("Ещё: о пьесе, источники нот, настройки")
            let scroll = walk.button("Лентой")
            Speed.signposts([SpeedMark(action: "panel.more", signpost: "panel.first-frame", budget: .panel)], in: self, act: {
                more.tap()
            }, until: { scroll.exists }, back: {
                walk.outside()
                _ = Speed.wait(since: Speed.now()) { !scroll.exists }
                walk.pause(0.5)
            })
        }
    }

    /// The open strip's «Следующая страница» until the pages in view are reported (`page-turn`), and back; the strip is
    /// touched open before a turn when it closed by its time, which the app's `page-turn` interval does not count.
    func testPageTurn() throws {
        try piece { walk in
            let strip = walk.element(id: "ml-strip")
            let next = walk.button("Следующая страница")
            let previous = walk.button("Предыдущая страница")
            var first: String?
            func press(_ turn: XCUIElement) {
                if !turn.exists {
                    strip.tap()
                    _ = turn.waitForExistence(timeout: 5)
                }
                turn.tap()
            }
            Speed.signposts([SpeedMark(action: "page-turn.button", signpost: "page-turn", budget: .pageTurn)], in: self, act: {
                first = strip.value as? String
                press(next)
            }, until: {
                strip.value as? String != first
            }, back: {
                press(previous)
                _ = Speed.wait(since: Speed.now()) { strip.value as? String == first }
                walk.pause(0.5)
            })
            Speed.gap("page-turn.swipe", .pageTurn, "a swipe, a tap at the edge and a pedal turn the page in the page itself: no mark from their start")
        }
    }

    /// Play until the player plays (`play.sound`), then its Pause, not timed.
    func testPlay() throws {
        try piece { walk in
            let play = walk.button("Слушать пьесу")
            let pause = walk.button("Пауза")
            Speed.signposts([SpeedMark(action: "play.sound", signpost: "play.sound", budget: .play)], in: self, act: {
                play.tap()
            }, until: { pause.exists }, back: {
                pause.tap()
                _ = play.waitForExistence(timeout: 10)
                walk.pause(0.5)
            })
            Speed.gap("play.first-buffer", .play, "the mark ends as the player plays; the first sound heard is the iPad's own check")
        }
    }

    /// The iPad turned to the other orientation each time, until the notes are back at the place in view
    /// (`rotation.blank-frame`).
    func testRotation() throws {
        try piece { walk in
            var landscape = true
            Speed.signposts([SpeedMark(action: "rotation", signpost: "rotation.blank-frame", budget: .rotation)], in: self,
                            settle: 1, act: {
                landscape.toggle()
                XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
            }, until: {
                let window = walk.app.windows.firstMatch.frame
                return (window.width > window.height) == landscape && walk.probe()?.ready == true
            }, back: { walk.pause(0.5) })
            Speed.gap("rotation.frames", .rotation, "a blank frame while turning is seen only on the iPad's screen (Instruments): the mark ends at the place in view")
        }
    }

    /// The notes as one continuous document («Лентой»), flicked up and back.
    func testScoreScroll() throws {
        try piece { walk in
            try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
            try walk.press(walk.button("Лентой"), "«Лентой» in «Ещё»")
            walk.outside()
            try walk.until("the notes as one document", timeout: 30) { $0.ready }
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
            Speed.gap("drag", .scroll, "the place's handles, the pencil and a panel's edge are no scroll view: no hitch marks; the iPad's own check")
        }
    }

    // MARK: - The recording's screen

    /// The recording opened from the library until Play can answer (`open-piece`), then «Библиотека», not timed.
    func testRecordingOpen() throws {
        try session(.landscapeLeft, Self.recording) { walk in
            let line = walk.button(beginning: "Этюд на слух")
            try walk.openRecording()
            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.need(line, "the recording's line in the library", timeout: 10)
            Speed.signposts([SpeedMark(action: "open-piece.recording", signpost: "open-piece", budget: .openPiece)], in: self, timeout: 30, act: {
                line.tap()
            }, until: {
                walk.probe().map { $0.screen == "recording" && $0.ready } ?? false
            }, back: {
                if let probe = walk.probe() { print("SPEED-PHASES open-piece.recording \(probe["phases"] ?? "-") stall=\(probe["stall"] ?? "-")") }
                walk.button("Библиотека").tap()
                _ = line.waitForExistence(timeout: 10)
                walk.pause(0.5)
            })
            Speed.gap("open-piece.recording.wave", .openPiece, "the mark ends when Play can answer; the wave of a recording never opened before is drawn when its levels are read")
        }
    }

    /// Play on the recording until its player plays (`play.sound`), then its Pause, not timed.
    func testRecordingPlay() throws {
        try recording { walk in
            let play = walk.button("Слушать запись")
            let pause = walk.button("Пауза")
            Speed.signposts([SpeedMark(action: "play.sound.recording", signpost: "play.sound", budget: .play)], in: self, act: {
                play.tap()
            }, until: { pause.exists }, back: {
                pause.tap()
                _ = play.waitForExistence(timeout: 10)
                walk.pause(0.5)
            })
            Speed.gap("play.first-buffer.recording", .play, "the mark ends as the player plays; the first sound heard is the iPad's own check")
        }
    }

    /// A touch of the wave, which puts the sound there (`tap`), until the frame that draws it.
    func testRecordingTap() throws {
        try recording { walk in
            let row = try walk.need(walk.waveRow(), "the wave's first row")
            var turn = 0
            Speed.signposts([SpeedMark(action: "tap.wave", signpost: "tap", budget: .tap)], in: self, settle: 0.5, act: {
                turn += 1
                row.coordinate(withNormalizedOffset: CGVector(dx: turn % 2 == 0 ? 0.3 : 0.6, dy: 0.4)).tap()
            }, until: { true }, back: { walk.pause(0.5) })
            Speed.gap("recording.position-frames", .scroll, "the sound's line drawn each frame while it plays is no scroll view: no hitch marks; the iPad's own check (Instruments)")
        }
    }

    /// «Звук записи» opened by the shelf's «Звук» until its first frame (`panel.first-frame`) with its content, then
    /// closed, not timed.
    func testRecordingSoundPanel() throws {
        try recording { walk in
            recordingPanel(walk, "panel.recording-sound", open: "ml-recording-sound", foot: walk.button("Вернуть как в записи"))
        }
    }

    /// «Отрезки записи» opened by the shelf's «Отрезки», the same way.
    func testRecordingSegmentsPanel() throws {
        try recording { walk in
            recordingPanel(walk, "panel.recording-segments", open: "ml-recording-segments", foot: walk.element(id: "ml-segments-save"))
        }
    }

    /// A panel of the recording's screen opened by its shelf button until its first frame with `foot`, the control at
    /// its foot, then closed, not timed.
    private func recordingPanel(_ walk: Walk, _ action: String, open id: String, foot: XCUIElement) {
        let open = walk.element(id: id)
        let close = walk.button("Закрыть панель")
        Speed.signposts([SpeedMark(action: action, signpost: "panel.first-frame", budget: .panel)], in: self, act: {
            open.tap()
        }, until: { foot.exists }, back: {
            close.tap()
            _ = Speed.wait(since: Speed.now()) { !foot.exists }
            walk.pause(0.5)
        })
    }

    /// A touch of a saved segment in «Отрезки записи» until the recording's player plays it (`play.sound`, as Play), then
    /// Pause, not timed. The segment is drawn by a held finger and saved with no name first.
    func testRecordingSegmentPlay() throws {
        try recording { walk in
            let row = try walk.need(walk.waveRow(), "the wave's first row")
            row.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.4))
                .press(forDuration: 1, thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
            try walk.until("a segment drawn") { $0.span("sel") != nil }
            try walk.press(walk.element(id: "ml-recording-segments"), "«Отрезки»")
            try walk.press(walk.element(id: "ml-segments-save"), "«Сохранить выделенное как отрезок»")
            try walk.press(walk.button("Сохранить отрезок"), "«Сохранить отрезок»")
            try walk.until("the segment saved") { $0["kept"] == "1/0" }
            let saved = walk.button(beginning: "Открыть отрезок")
            let pause = walk.button("Пауза")
            Speed.signposts([SpeedMark(action: "play.sound.segment", signpost: "play.sound", budget: .play)], in: self, act: {
                saved.tap()
            }, until: { pause.exists }, back: {
                pause.tap()
                _ = walk.button("Слушать место").waitForExistence(timeout: 10)
                walk.pause(0.5)
            })
        }
    }

    /// A step of the wave closer by «Растянуть запись» until the row drawn close is on the screen (`zoom`), then «Вся
    /// запись», not timed.
    func testRecordingZoom() throws {
        try recording { walk in
            let closer = walk.button("Растянуть запись")
            let all = walk.wholeRecording()
            Speed.signposts([SpeedMark(action: "zoom.step", signpost: "zoom", budget: .tap)], in: self, act: {
                closer.tap()
            }, until: { all.exists }, back: {
                all.tap()
                _ = Speed.wait(since: Speed.now()) { !all.exists }
                walk.pause(0.5)
            })
            Speed.gap("zoom.pinch", .scroll, "two fingers over the wave are no scroll view: no hitch marks; the iPad's own check")
        }
    }

    /// The piece's recording chosen among its sources in «Ещё» until its Play can answer (`view-switch`), then «К нотам», not
    /// timed here.
    func testNotesToRecording() throws {
        try materials { walk in
            let menu = walk.button("Ещё: о пьесе, источники нот, настройки")
            let row = walk.element(id: "ml-materials-recording")
            Speed.signposts([SpeedMark(action: "view-switch.to-recording", signpost: "view-switch", budget: .openPiece)], in: self, timeout: 30, act: {
                menu.tap()
                _ = row.waitForExistence(timeout: 5)
                row.tap()
            }, until: {
                walk.probe().map { $0.screen == "recording" && $0.ready } ?? false
            }, back: {
                walk.button("К нотам").tap()
                _ = Speed.wait(since: Speed.now()) { walk.probe().map { $0.screen == "score" && $0.ready } ?? false }
                walk.pause(0.5)
            })
        }
    }

    /// «К нотам» until the notes are back on the screen (`view-switch`); the recording is chosen again, not timed.
    func testRecordingToNotes() throws {
        try materials { walk in
            try walk.chooseRecording()
            Speed.signposts([SpeedMark(action: "view-switch.to-notes", signpost: "view-switch", budget: .openPiece)], in: self, act: {
                walk.button("К нотам").tap()
            }, until: {
                walk.probe().map { $0.screen == "score" && $0.ready } ?? false
            }, back: {
                try? walk.chooseRecording()
            })
        }
    }

    /// A sound's file that came from another app until «Добавить запись» asks where it goes (`intake-choice`: the file
    /// looked at, the dialog drawn). The file comes as the app is launched (`-ml-screens-incoming`), so each
    /// repetition launches the app again; the launch itself is outside the mark.
    func testIncomingSoundToItsChoice() throws {
        try incoming("sound", SpeedMark(action: "intake.choice", signpost: "intake-choice", budget: .panel)) { walk in
            walk.element(id: "ml-intake-add").exists
        }
    }

    /// «Звук из видео» shown until the first of the video's wave is drawn (`video.first-wave`), on the walk's 50 seconds
    /// of sound; an hour's concert shows its first 20 seconds' wave as soon, the rest after.
    func testVideoSoundToItsFirstWave() throws {
        try incoming("video", SpeedMark(action: "video.first-wave", signpost: "video.first-wave", budget: .openPiece)) { walk in
            let play = walk.element(id: "ml-video-play")
            return play.exists && play.isEnabled
        }
    }

    // MARK: - Helpers

    /// What `-ml-screens-incoming` names comes at each launch until `shown`; the app is closed between two.
    private func incoming(_ what: String, _ mark: SpeedMark, shown: @escaping (Walk) -> Bool) throws {
        try Speed.asked()
        continueAfterFailure = true
        XCUIDevice.shared.orientation = .landscapeLeft
        let walk = Walk(tag: "speed", dark: false, test: self)
        defer {
            walk.app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }
        Speed.signposts([mark], in: self, timeout: 40, settle: 0.5, act: {
            walk.launch(["-ml-screens-reset", "-ml-screens-incoming", what])
        }, until: { shown(walk) }, back: { walk.app.terminate() })
    }

    /// The speed's popover by a touch of the number's middle (`tap()` pressed −) until its ramp shows, its first opening in
    /// the app counted too (#1262); closing is not timed.
    private func speedPopover(_ walk: Walk, _ action: String) throws {
        let open = walk.tempo()
        let ramp = walk.element("Ускорять по кругу")
        Speed.signposts([SpeedMark(action: action, signpost: "speed-popover.first-frame", budget: .panel)], in: self, fromTheFirst: true, act: {
            open.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }, until: { ramp.exists }, back: {
            walk.outside()
            _ = Speed.wait(since: Speed.now()) { !ramp.exists }
            walk.pause(0.5)
        })
    }

    /// The app in landscape and light on a library of 201 pieces (`-ml-screens-copies`), its list shown, put away
    /// after `body`.
    private func library(_ body: (Walk) throws -> Void) throws {
        try session(.landscapeLeft, ["-ml-screens-reset", "-ml-screens-copies", String(Self.copies)]) { walk in
            try walk.need(walk.element(id: "ml-library-list"), "the library of \(Self.copies) pieces", timeout: 120)
            try body(walk)
        }
    }

    /// Für Elise opened from the empty library's first-launch page in `orientation`, its notes ready and its sound loaded.
    private func piece(_ orientation: UIDeviceOrientation = .landscapeLeft, _ body: (Walk) throws -> Void) throws {
        try session(orientation, ["-ml-screens-reset"]) { walk in
            try walk.openFurElise()
            try walk.until("the notes ready", timeout: 60) { $0.screen == "score" && $0.ready }
            let play = walk.button("Слушать пьесу")
            try walk.see("the sound loaded", timeout: 60) { play.isEnabled }
            try body(walk)
        }
    }

    /// The library with the walk's one recording in it (RecordingSeed).
    private static let recording = ["-ml-screens-reset", "-ml-screens-recording"]

    /// The walk's recording opened from the library in landscape, its sound ready and its wave drawn.
    private func recording(_ body: (Walk) throws -> Void) throws {
        try session(.landscapeLeft, Self.recording) { walk in
            try walk.openRecording()
            try walk.until("the wave drawn", timeout: 60) { $0.on("wave") }
            try body(walk)
        }
    }

    /// The walk's piece with notes and a recording opened from the library in landscape, on its notes (RecordingSeed).
    private func materials(_ body: (Walk) throws -> Void) throws {
        try session(.landscapeLeft, ["-ml-screens-reset", "-ml-screens-materials"]) { walk in
            try walk.openNotesWithRecording()
            try body(walk)
        }
    }

    private func session(_ orientation: UIDeviceOrientation, _ arguments: [String], _ body: (Walk) throws -> Void) throws {
        try Speed.asked()
        continueAfterFailure = true
        XCUIDevice.shared.orientation = orientation
        let walk = Walk(tag: "speed", dark: false, test: self)
        defer {
            walk.app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }
        walk.launch(arguments)
        try body(walk)
    }
}

private extension Walk {
    /// The library's row `index` from the top among those in view (Für Elise's copies).
    func row(_ index: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Für Elise")).element(boundBy: index)
    }
}
