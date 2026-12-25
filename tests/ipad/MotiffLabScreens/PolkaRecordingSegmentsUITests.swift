import UIKit
import XCTest

/// The saved segments and marks of a recording on its screen of the kit «Полка» (Workspace/PolkaRecording; version 2.0,
/// stage 2; canvas B-148; brief 4.13.10; Andrei's answer 1 of 16 December), launched on a library that holds one piece
/// that is only a recording (`-ml-screens-recording`): a finger moved along the wave draws a segment that goes
/// round; «Закладка» puts a bookmark while the sound plays on and its notice offers the name; «Отрезки» opens «Отрезки записи»
/// with the mark in it; «Сохранить выделенное как отрезок» asks the name and saves, then waits for another segment; a
/// touch of the mark's row puts the sound at its point and of the segment's row makes it the loop and plays it; the
/// row's button renames and removes, and «Вернуть» brings the removed one back; the flag on the wave opens the
/// segment as its row does; and what is kept is there when the piece opens again.
/// Each asserts by the probe (`… sel= loop= playing= kept=<segments>/<marks>`) and the screen's names. Landscape and
/// portrait always; the pictures when they are asked for (SCREENS_DIR).
@MainActor
final class PolkaRecordingSegmentsUITests: XCTestCase {
    func testLandscape() throws { try keep(.landscapeLeft) }

    func testPortrait() throws { try keep(.portrait) }

    private func keep(_ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-segments-" + (orientation.isLandscape ? "land" : "port"), dark: false, test: self)
        walk.launch(["-ml-screens-reset", "-ml-screens-recording"])
        defer { walk.app.terminate() }
        do {
            try walk.openRecording()
            try walk.until("the wave drawn", timeout: 30) { $0.on("wave") && ($0.int("length") ?? 0) > 0 && $0["kept"] == "0/0" }
            let drawn = try draw(walk)
            let marked = try mark(walk)
            try save(walk, drawn)
            try touch(walk, drawn, mark: marked)
            try renameAndRemove(walk)
            try flagAndReopen(walk, drawn)
        } catch {
            walk.failed("segments")
            throw error
        }
    }

    /// A finger moved along the wave's first row (no hold needed; the walk's held start draws as well): the segment
    /// between the two places, «Повтор» on, the sound standing as it stood.
    private func draw(_ walk: Walk) throws -> Range<Int> {
        let row = try walk.need(walk.waveRow(), "the wave's first row")
        let from = row.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.4))
        let to = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        from.press(forDuration: 1, thenDragTo: to)
        // «Повтор» is on from the finger's first move, and the end goes on with it: read once three looks see the same.
        var looks: [Range<Int>?] = []
        let whole = try walk.until("a segment drawn by the finger") { probe in
            looks = looks.suffix(2) + [probe.span("sel")]
            return looks.count == 3 && looks.allSatisfy { $0 != nil && $0 == looks[0] } && probe.on("loop") && !probe.on("playing")
        }
        guard let drawn = whole.span("sel") else { throw walk.miss("the segment in the probe") }
        XCTAssertGreaterThan(drawn.upperBound - drawn.lowerBound, 2_000, "as long as the finger went")
        try walk.need(walk.said("отрезок записи"), "the place block of the segment drawn")
        walk.shot("segments-drawn")
        return drawn
    }

    /// «Закладка» while the sound plays: the mark is kept, the sound plays on, and the notice's «Назвать закладку» asks its
    /// name. The moments the mark lies between.
    private func mark(_ walk: Walk) throws -> ClosedRange<Int> {
        try walk.press(walk.button("Слушать место"), "Play of the segment")
        let before = try walk.until("the segment playing") { $0.on("playing") }
        try walk.press(walk.element(id: "ml-recording-mark"), "«Закладка»")
        // The notice stays the kit's 4 s: it is looked for and its action pressed first, the probe asked after. A slow
        // simulator's queries (the tag run of 1.21) took longer than the notice stayed.
        try walk.need(walk.said("Закладка на"), "the notice of the bookmark")
        walk.shot("segments-marked", settle: 0)
        try walk.press(walk.button("Назвать закладку"), "«Назвать закладку» of the notice")
        let after = try walk.until("a mark kept while the sound plays on") { $0["kept"] == "0/1" && $0.on("playing") }
        let name = walk.app.textFields["Название закладки"]
        try walk.need(name, "the mark's name")
        name.typeText("вход")
        try walk.press(walk.button("Сохранить название"), "«Сохранить название»")
        try walk.press(walk.button("Пауза"), "Pause")
        try walk.until("the sound paused") { !$0.on("playing") }
        try walk.need(walk.button(beginning: "Перейти к закладке «вход»"), "the mark's flag on the wave, with its name")
        // The sound went round the segment between the two looks: the mark is in the segment, wherever in it.
        guard let one = before.int("at"), let other = after.int("at") else { throw walk.miss("the sound's place in the probe") }
        return min(one, other)...max(one, other)
    }

    /// «Отрезки» opens the panel with the mark; «Сохранить выделенное как отрезок» asks the name, saves the segment and
    /// then waits for another.
    private func save(_ walk: Walk, _ drawn: Range<Int>) throws {
        try walk.press(walk.element(id: "ml-recording-segments"), "«Отрезки»")
        try walk.need(walk.element(id: "ml-panel"), "«Отрезки записи»")
        try walk.need(walk.said("Касание закладки ставит звук в её точку"), "what a touch of a mark does")
        let save = walk.element(id: "ml-segments-save")
        try walk.press(save, "«Сохранить выделенное как отрезок»")
        let name = walk.app.textFields["Название отрезка"]
        try walk.need(name, "the segment's name, asked at once")
        try walk.need(walk.said("Название можно дать сейчас или позже"), "the name is no condition")
        name.typeText("тема")
        walk.shot("segments-name")
        try walk.press(walk.button("Сохранить отрезок"), "«Сохранить отрезок»")
        let kept = try walk.until("the segment saved") { $0["kept"] == "1/1" }
        XCTAssertEqual(kept.span("sel"), drawn, "the saved segment is the one in the loop")
        try walk.need(walk.button(beginning: "Открыть отрезок «тема»"), "the segment's row")
        try walk.need(walk.said("1 отрезок"), "the panel counts what is kept")
        try walk.see("nothing more to save of a saved segment") { !save.isEnabled }
        walk.shot("segments-panel")
    }

    /// A touch of the mark's row puts the sound at its point and starts nothing; a touch of the segment's row, with
    /// no segment and «Повтор» off, makes it the loop and plays it.
    private func touch(_ walk: Walk, _ drawn: Range<Int>, mark: ClosedRange<Int>) throws {
        try walk.press(walk.button("Снять место"), "«Снять место»")
        try walk.until("no segment") { $0["sel"] == "none" }
        XCTAssertFalse(walk.button("Вернуть").exists, "a saved segment taken off is in the list: no way back is offered")
        try walk.press(walk.button(beginning: "Перейти к закладке «вход»"), "the mark's row")
        let moved = try walk.until("the sound at the mark") { probe in probe.int("at").map { drawn.contains($0) } ?? false }
        XCTAssertFalse(moved.on("playing"), "a mark starts nothing")
        XCTAssertTrue(drawn.contains(mark.lowerBound) || drawn.contains(mark.upperBound), "the mark was put inside the segment (\(mark), \(drawn))")

        try walk.press(walk.button(beginning: "Открыть отрезок «тема»"), "the segment's row")
        try walk.until("the saved segment going round") { $0.span("sel") == drawn && $0.on("loop") && $0.on("playing") }
        try walk.need(walk.said("тема"), "the place block names the segment")
        try walk.press(walk.button("Пауза"), "Pause")
        try walk.until("the sound paused") { !$0.on("playing") }
    }

    /// The row's button: a name changed, the segment removed and brought back by its notice.
    private func renameAndRemove(_ walk: Walk) throws {
        let more = walk.button("Отрезок «тема»: переименовать или удалить")
        try walk.press(more, "the row's button")
        try walk.press(walk.button("Переименовать отрезок"), "«Переименовать отрезок»")
        let name = walk.app.textFields["Название отрезка"]
        try walk.need(name, "the segment's name, as it is")
        XCTAssertEqual(name.value as? String, "тема")
        name.typeText(" первая")
        try walk.press(walk.button("Сохранить название"), "«Сохранить название»")
        try walk.need(walk.button(beginning: "Открыть отрезок «тема первая»"), "the row under its new name")

        try walk.press(walk.button("Отрезок «тема первая»: переименовать или удалить"), "the row's button again")
        try walk.press(walk.button("Удалить отрезок"), "«Удалить отрезок»")
        // The notice before the probe and its «Вернуть» at once: it stays 4 s (as «Назвать закладку» above).
        try walk.need(walk.said("Отрезок удалён"), "the notice of the removal")
        walk.shot("segments-removed", settle: 0)
        try walk.press(walk.button("Вернуть"), "«Вернуть»")
        try walk.until("the segment back, the mark kept") { $0["kept"] == "1/1" }
        try walk.need(walk.button(beginning: "Открыть отрезок «тема первая»"), "the row back under its name")
    }

    /// The panel closed, the segment's flag on the wave opens it as its row does; the piece opened again has what was
    /// kept.
    private func flagAndReopen(_ walk: Walk, _ drawn: Range<Int>) throws {
        try walk.press(walk.button("Закрыть панель"), "the panel's close button")
        try walk.see("the panel gone") { !walk.element(id: "ml-panel").exists }
        try walk.press(walk.button("Снять место"), "«Снять место»")
        try walk.until("no segment") { $0["sel"] == "none" }
        try walk.press(walk.button(beginning: "Открыть отрезок «тема первая»"), "the segment's flag on the wave")
        try walk.until("the segment going round from its flag") { $0.span("sel") == drawn && $0.on("playing") }
        try walk.press(walk.button("Пауза"), "Pause")
        walk.shot("segments-flags")

        try walk.press(walk.button("Библиотека"), "«Библиотека»")
        try walk.see("the library back", timeout: 10) { !walk.element(id: "ml-wave").exists }
        try walk.openRecording()
        try walk.until("the segment and the mark kept with the piece") { $0["kept"] == "1/1" }
        try walk.need(walk.button(beginning: "Открыть отрезок «тема первая»"), "the segment's flag after the piece is opened again")
    }
}
