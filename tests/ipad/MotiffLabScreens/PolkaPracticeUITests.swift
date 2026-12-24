import UIKit
import XCTest

/// A place practised at the instrument (canvas B-44, B-48, B-65, B-106, O-03), each by a musician's task on «К Элизе»
/// worked at (WorkedPiece): slower than the piece and faster lap by lap, with a bar counted before the music, under the
/// metronome that then goes silent for some bars, and one's own recordings of a phrase with the trace they leave in the
/// notes. The recordings are the walk's own (`-ml-screens-takes`): the simulator has no one to play into its microphone.
@MainActor
final class PolkaPracticeUITests: XCTestCase {
    func off_testAPhraseSlowerThenFaster() throws { try speed(.light) }
    func off_testAPhraseSlowerThenFasterDark() throws { try speed(.dark) }

    func off_testAPhraseUnderTheMetronome() throws { try metronome(.light) }
    func off_testAPhraseUnderTheMetronomeDark() throws { try metronome(.dark) }

    func off_testListeningToOneself() throws { try takes(.light) }
    func off_testListeningToOneselfDark() throws { try takes(.dark) }

    func off_testWhereOneWorked() throws { try trace(.light) }
    func off_testWhereOneWorkedDark() throws { try trace(.dark) }

    /// Half the speed, a bar counted before the phrase, and the repeat that speeds up. The count's picture is taken at
    /// once after Play, at a speed where the bar lasts longest; what is asserted is only the sound that follows it.
    private func speed(_ look: ScreensLook) throws {
        try WorkedPiece.journey("practice", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try walk.press(walk.tempo(), "the tempo's «Скорость»")
            try walk.press(walk.button("50 %"), "the preset «50 %»")
            walk.outside()
            try walk.see("half the speed") { walk.tempo().value as? String == "50 %" }

            try piece.tool("Метроном")
            try piece.turn("Отсчёт", on: true)
            walk.shot("practice-1-count-on")
            try piece.closePanel()
            try walk.press(walk.button("Слушать место"), "Play of the place", timeout: 30)
            walk.shot("practice-2-counting", settle: 0)
            try walk.until("the place sounds after the count", timeout: 15) {
                $0.on("playing") && ($0.int("tick") ?? 0) > WorkedPiece.second.lowerBound
            }
            try piece.pause()

            try walk.press(walk.tempo(), "the tempo's «Скорость»")
            let ramp = walk.app.switches["Ускорять по кругу"]
            try walk.press(ramp, "«Ускорять по кругу»")
            try walk.see("the ramp on") { ramp.value as? String == "1" }
            walk.shot("practice-3-ramp")
            walk.outside()
            try walk.see("the popover closed") { !ramp.exists }
            walk.shot("practice-4-ramp-shelf")
        }
    }

    private func metronome(_ look: ScreensLook) throws {
        try WorkedPiece.journey("metronome", look, of: self) { piece in
            let walk = piece.walk
            let metronome = walk.element(id: "ml-panel").switches["Метроном"]
            try piece.next(WorkedPiece.second)
            try piece.tool("Метроном")
            try walk.need(walk.element(id: "ml-metronome-panel"), "the metronome's panel")
            try walk.press(metronome, "the metronome's switch")
            let onTheShelf = walk.element(id: "ml-metronome")
            try walk.see("the metronome lit on the shelf") { onTheShelf.isSelected }
            walk.shot("metronome-1-on")
            try piece.pressInPanel("Доля пополам")
            try piece.turn("Щелчок с перерывами", on: true)
            walk.shot("metronome-2-silent-bars")
            try piece.closePanel()
            try walk.press(onTheShelf, "the metronome on the shelf")
            try walk.see("the metronome off by its touch, no panel") { !onTheShelf.isSelected && !walk.element(id: "ml-metronome-panel").exists }
        }
    }

    /// The second phrase with two recordings of itself and one of two of its bars: the newest heard, what one may do with
    /// it, and where they are kept.
    private func takes(_ look: ScreensLook) throws {
        try WorkedPiece.journey("takes", look, of: self, ["-ml-screens-takes"]) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try piece.tool("Записать себя")
            try walk.need(piece.inPanel("Новый и прежний подряд"), "the two recordings one after the other", timeout: 10)
            walk.shot("takes-1-panel", settle: 1)
            try piece.pressInPanel("Слушать: Сегодня")
            walk.shot("takes-2-heard", settle: 0)
            try piece.pressInPanel("Ещё о записи")
            try walk.need(walk.button("Сравнить со звуком нот"), "what one may do with a recording")
            walk.shot("takes-3-more")
            walk.outside()
            try walk.see("the recording's menu closed") { !walk.button("Сравнить со звуком нот").exists }
            try piece.closePanel()
        }
    }

    /// The trace of the work asked for in «Ещё»: its lines under the notes, the card of a phrase worked at, and that
    /// phrase chosen from it.
    private func trace(_ look: ScreensLook) throws {
        try WorkedPiece.journey("trace", look, of: self, ["-ml-screens-takes"]) { piece in
            let walk = piece.walk
            try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
            try walk.press(walk.button("Где вы работали"), "«Где вы работали»", timeout: 10)
            try walk.need(walk.said("След работы"), "the trace's strip")
            walk.shot("trace-1-lines", settle: 1)
            try WorkedPiece.spot(of: 7, at: 0.5, walk).tap()
            try walk.need(walk.element(id: "ml-trace-card"), "the card of the phrase worked at")
            walk.shot("trace-2-card")
            try walk.press(walk.element(id: "ml-trace-choose"), "«Выбрать это место»")
            try piece.chosen(WorkedPiece.second)
        }
    }
}
