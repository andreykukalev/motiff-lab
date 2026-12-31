import XCTest

/// More speed tests (SpeedUITests, whose launch and report these are): a sound that comes from another app, and the whole
/// piece's picture.
extension SpeedUITests {
    /// The notification the app's seed waits for (`RecordingSeed.asks`).
    private static let incoming = "lab.motiff.screens.incoming"

    /// A sound's file that came from another app until «Добавить запись» asks where it goes (`intake-choice`: the dialog
    /// drawn, the file still being looked at), in an app that runs already and shows its library, so nothing of a launch is in
    /// it. The first the app ever takes is counted (`fromTheFirst`).
    func testIncomingSoundToItsChoice() throws {
        try session(.landscapeLeft, ["-ml-screens-reset", "-ml-screens-incoming", "asked"]) { walk in
            try walk.need(walk.button(beginning: "Für Elise"), "the library's first-launch page", timeout: 60)
            walk.pause(3)
            let add = walk.element(id: "ml-intake-add")
            Speed.signposts([SpeedMark(action: "intake.choice", signpost: "intake-choice", budget: .panel)], in: self, settle: 0.5, fromTheFirst: true, act: {
                CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(Self.incoming as CFString), nil, nil, true)
            }, until: { add.exists }, back: {
                walk.button("Отмена").tap()
                _ = Speed.wait(since: Speed.now()) { !add.exists }
                walk.pause(0.5)
            })
        }
    }

    /// «Вся пьеса» from the open strip until the picture of Für Elise's 106 bars is on the screen (`whole-piece.picture`).
    /// The picture is kept while the piece is open, so the piece is opened again for each.
    func testWholePiece() throws {
        try session(.landscapeLeft, ["-ml-screens-reset"]) { walk in
            try walk.openFurElise()
            let ready = { walk.probe().map { $0.screen == "score" && $0.ready } ?? false }
            XCTAssertTrue(Speed.wait(since: Speed.now(), timeout: 60, until: ready), "the notes ready")
            let whole = walk.element(id: "ml-whole-piece")
            Speed.signposts([SpeedMark(action: "whole-piece.picture", signpost: "whole-piece.picture", budget: .openPiece)], in: self, timeout: 20, act: {
                try? walk.touchInStrip("Вся пьеса")
            }, until: {
                // The phases since the piece was opened (ProbeCounts): none of a picture that failed.
                walk.probe()?["phases"]?.contains("whole@") ?? false
            }, back: {
                walk.button("Закрыть").tap()
                _ = Speed.wait(since: Speed.now()) { !whole.exists }
                try? walk.leaveForAnother()
                try? walk.press(walk.button(beginning: "Für Elise"), "Für Elise in the library", timeout: 10)
                _ = Speed.wait(since: Speed.now(), timeout: 30, until: ready)
                walk.pause(1)
            })
        }
    }
}

extension Walk {
    /// From a piece's screen to the library with that piece closed, so that it opens anew: «Менуэт соль мажор» was opened in its place.
    func leaveForAnother() throws {
        try press(button("Библиотека"), "«Библиотека»")
        try press(button(beginning: "Все пьесы"), "«Все пьесы»", timeout: 10)
        try press(button(beginning: "Менуэт соль мажор"), "another piece", timeout: 10)
        try until("the other piece", timeout: 30) { $0.screen == "score" && $0.ready }
        try press(button("Библиотека"), "«Библиотека» again")
    }
}
