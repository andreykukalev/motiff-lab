import UIKit
import XCTest

/// A place practised at the instrument (canvas B-44, B-48, B-65, B-106, O-03), each by a musician's task on «К Элизе»
/// worked at (WorkedPiece): slower than the piece and faster lap by lap, with two bars counted before the music, under the
/// metronome that then goes silent for some bars, and one's own recordings of a phrase with the trace they leave in the
/// notes. The recordings are the walk's own (`-ml-screens-takes`): the simulator has no one to play into its microphone.
@MainActor
final class PolkaPracticeUITests: XCTestCase {
    func testAPhraseSlowerThenFaster() throws { try speed(.light) }
    func testAPhraseSlowerThenFasterDark() throws { try speed(.dark) }

    func testAPhraseUnderTheMetronome() throws { try metronome(.light) }
    func testAPhraseUnderTheMetronomeDark() throws { try metronome(.dark) }

    func testListeningToOneself() throws { try takes(.light) }
    func testListeningToOneselfDark() throws { try takes(.dark) }

    func testWhereOneWorked() throws { try trace(.light) }
    func testWhereOneWorkedDark() throws { try trace(.dark) }

    /// Half the tempo, two bars counted before the phrase, and the repeat that speeds up. The count's picture is taken at
    /// once after Play, at a tempo where the count lasts 5 s; what is asserted is only the sound that follows it.
    private func speed(_ look: ScreensLook) throws {
        try WorkedPiece.journey("practice", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            let controls = PieceControls(walk: walk)
            try controls.speed(.half)
            try controls.countIn(on: true, picture: "practice-1-count-on")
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
            try walk.press(walk.element(id: "ml-metronome-settings"), "«^» beside the metronome")
            try walk.need(walk.element(id: "ml-metronome-panel"), "the metronome's panel")
            try walk.press(metronome, "the metronome's switch")
            let onTheShelf = walk.element(id: "ml-metronome")
            try walk.see("the metronome lit on the shelf") { onTheShelf.isSelected }
            walk.shot("metronome-1-on")
            try ownTempo(piece)
            try piece.pressInPanel("Доля пополам")
            try piece.turn("Щелчок с перерывами", on: true)
            walk.shot("metronome-2-silent-bars")
            try piece.closePanel()
            try walk.press(onTheShelf, "the metronome on the shelf")
            try walk.see("the metronome off by its touch, no panel") { !onTheShelf.isSelected && !walk.element(id: "ml-metronome-panel").exists }
        }
    }

    /// The metronome's two tempos (issue #1334; IN-27): with the music it is the notes', whatever it is without; without the music it is
    /// its own once set, while the notes play too, until «Темп пьесы» brings the notes' back.
    private func ownTempo(_ piece: WorkedPiece) throws {
        let walk = piece.walk
        let alone = walk.element("Темп без музыки"), withMusic = walk.element("С музыкой")
        func reads(_ eighths: Int, _ what: String) throws {
            try walk.see(what) {
                alone.value as? String == "\(eighths) восьмых в минуту" && withMusic.value as? String == "144 восьмых в минуту"
            }
        }
        try WorkedPiece.show(alone, walk)
        try reads(144, "both tempos the notes'")
        alone.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        try reads(145, "a tempo of its own without the music")
        try piece.play()
        try reads(145, "the notes' tempo with them while they play, its own kept")
        try piece.pause()
        try reads(145, "its own tempo still")
        try piece.pressInPanel("Темп пьесы")
        try reads(144, "the notes' tempo back")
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
            try piece.pressInPanel("Слушать: Дубль")
            walk.shot("takes-2-heard", settle: 0)
            try piece.pressInPanel("Ещё о дубле")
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
