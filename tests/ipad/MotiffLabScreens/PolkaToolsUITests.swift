import UIKit
import XCTest

/// The tools of a place (canvas B-06, B-08, B-09, B-22, B-41, B-45, B-49, B-92, B-107, O-01, O-04), each by a musician's
/// task on «К Элизе» worked at (WorkedPiece): the notes falling onto the keyboard and the two hands' rhythm, the rhythm
/// heard, counted and read, one's own melody over the chords going round, signs, anchor notes and fingers of a passage
/// read, and a phrase played with its notes hidden. The metronome and «Записать себя»: PolkaPracticeUITests.
@MainActor
final class PolkaToolsUITests: XCTestCase {
    func testNotesFallingOnTheKeyboard() throws { try lanes(.light) }
    func testNotesFallingOnTheKeyboardDark() throws { try lanes(.dark) }

    func testTheRhythmOfAPlace() throws { try rhythm(.light) }
    func testTheRhythmOfAPlaceDark() throws { try rhythm(.dark) }

    func testChordsGoingRound() throws { try chords(.light) }
    func testChordsGoingRoundDark() throws { try chords(.dark) }

    func testHelpWithReadingAndFingers() throws { try reading(.light) }
    func testHelpWithReadingAndFingersDark() throws { try reading(.dark) }

    func testAPhraseWithItsNotesHidden() throws { try hidden(.light) }
    func testAPhraseWithItsNotesHiddenDark() throws { try hidden(.dark) }

    private func lanes(_ look: ScreensLook) throws {
        try WorkedPiece.journey("lanes", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try piece.tools()
            walk.shot("tools")
            try piece.pressInPanel("Полосы на клавиатуре")
            try walk.need(walk.button("Закрыть"), "«Крупно» with its ×", timeout: 10)
            try walk.see("the lanes drawn", timeout: 20) { walk.button("Авто").isEnabled && walk.button("Авто").isSelected }
            walk.shot("lanes-1-keyboard", settle: 2)
            try piece.play()
            walk.shot("lanes-2-playing", settle: 1)
            try Rounds(walk: walk, place: WorkedPiece.second).unbroken(2)
            try piece.pause()
            try leadLanes(walk)
            try walk.press(walk.button("Сколько тактов видно: больше"), "a bar more")
            try walk.press(walk.button("Сколько октав видно: больше"), "an octave more")
            try walk.see("«Авто» off", timeout: 4) { !walk.button("Авто").isSelected }
            walk.shot("lanes-3-scale")
            try walk.press(walk.button("Авто"), "«Авто»")
            try walk.see("«Авто» on again", timeout: 4) { walk.button("Авто").isSelected }
            try walk.press(walk.button("Что показывают полосы"), "«Что показывают полосы»")
            try walk.press(walk.button("Ритм двух рук"), "«Ритм двух рук»")
            try walk.need(walk.said("руки вместе"), "the two hands' rhythm")
            walk.shot("lanes-4-hands", settle: 2)
            try walk.press(walk.button("Ноты крупно"), "«Ноты крупно»")
            walk.shot("lanes-5-large-notes", settle: 2)
            try walk.press(walk.button("Закрыть"), "the ×")
            try walk.need(walk.button("Библиотека"), "the pages again")
            try piece.chosen(WorkedPiece.second)
        }
    }

    /// The falling notes led down by the finger while the sound is paused: the music goes on under it, inside the place,
    /// and stays where it was let go (#1119).
    private func leadLanes(_ walk: Walk) throws {
        let before = walk.probe()?.int("tick") ?? 0
        let lanes = try walk.need(walk.element(id: "ml-lanes"), "the lanes")
        lanes.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
            .press(forDuration: 0.1, thenDragTo: lanes.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        try walk.until("the music further on, inside the place, paused") { probe in
            let tick = probe.int("tick") ?? 0
            return tick > before && WorkedPiece.second.contains(tick) && !probe.on("playing")
        }
    }

    private func rhythm(_ look: ScreensLook) throws {
        try WorkedPiece.journey("rhythm", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try piece.tool("Ритм")
            try walk.need(walk.app.switches["Счёт над нотами"], "«Счёт над нотами»")
            walk.shot("rhythm-1-panel")
            try piece.turn("Ритм без высоты", on: true)
            try piece.turn("Счёт над нотами", on: true)
            walk.shot("rhythm-2-counted", settle: 2)
            try piece.play()
            try piece.pause()
            try piece.pressInPanel("Как устроен ритм этого места")
            try walk.need(walk.said("Ритмические рисунки"), "the figures the place repeats", timeout: 10)
            walk.shot("rhythm-3-figures")
            try piece.closePanel()
        }
    }

    private func chords(_ look: ScreensLook) throws {
        try WorkedPiece.journey("chords", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try piece.tool("Аккорды по кругу")
            try walk.need(walk.said("Аккорды места, по тактам"), "the place's chords", timeout: 10)
            walk.shot("chords-1-panel")
            try piece.turn("Аккорды по кругу", on: true)
            try piece.play()
            try walk.need(walk.said("Что звучит"), "the chord that sounds")
            walk.shot("chords-2-playing")
            try piece.pause()
            try piece.turn("Аккорды по кругу", on: false)
        }
    }

    /// The third phrase read: its anchor notes named on the sheet, its signs explained, and fingers suggested for it and
    /// kept as the musician's own.
    private func reading(_ look: ScreensLook) throws {
        try WorkedPiece.journey("reading", look, of: self) { piece in
            let walk = piece.walk
            try piece.chooseThird()
            try piece.tool("Помощь в чтении")
            try piece.turn("Подписи опорных нот", on: true)
            walk.shot("reading-1-anchors", settle: 2)
            try piece.pressInPanel("Объяснить знаки в этих тактах")
            let signs = walk.element(id: "ml-panel").buttons.matching(NSPredicate(format: "label CONTAINS %@", "такт"))
            try walk.need(signs.firstMatch, "the signs of the place", timeout: 10)
            walk.shot("reading-2-signs")
            // Test 3 of build 1.30: closed, the same button brings the same tool back; pressed once more, it closes it.
            try piece.closePanel()
            try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
            try walk.need(signs.firstMatch, "the signs again, not the list of the tools", timeout: 10)
            try walk.press(walk.element(id: "ml-tools"), "«Инструменты» again")
            try walk.see("the panel closed by its button") { !walk.element(id: "ml-panel").exists }

            try piece.tool("Помощь в чтении")
            try piece.pressInPanel("Подсказка пальцев")
            try walk.need(walk.said("Меньше перемещений"), "the ways to finger the place", timeout: 15)
            walk.shot("reading-3-fingers", settle: 2)
            try walk.press(walk.button("Оставить как свои"), "«Оставить как свои»")
            try walk.need(walk.said("Цифры теперь ваши"), "the digits kept as the musician's")
            walk.shot("reading-4-own-digits", settle: 0)
            try walk.press(walk.button("Убрать"), "«Убрать»")
            try walk.press(walk.element(id: "ml-fingers-show"), "«Показать в нотах» in its place, the panel open")
            try walk.need(walk.said("Меньше перемещений"), "the ways again", timeout: 15)
        }
    }

    /// The second phrase from memory: its notes hidden, one hint taken, the notes open for the check and hidden again.
    private func hidden(_ look: ScreensLook) throws {
        try WorkedPiece.journey("hidden", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try piece.tool("Спрятать ноты")
            try walk.need(piece.inPanel("Показать ноты"), "the panel still open, its row the way back")
            try piece.closePanel()
            try walk.need(walk.said("Фраза 2 спрятана"), "the plate of the phrase hidden")
            // The engraved notes are no elements of VoiceOver's: the app's own bars say what is hidden (#1229, E-closed-15).
            try walk.see("bar 6 says its notes are hidden") { walk.element("такт 6").value as? String == "Ноты спрятаны" }
            walk.shot("hidden-1")
            try walk.press(walk.button("Подсказки"), "«Подсказки»")
            try walk.press(walk.button("Первая нота каждой руки"), "the lightest hint", timeout: 10)
            walk.shot("hidden-2-hints")
            // The hints stand over the left of the page, down to the shelf.
            walk.outside(at: CGVector(dx: 0.8, dy: 0.3))
            try walk.see("the hints closed") { !walk.button("Первая нота каждой руки").exists }
            walk.shot("hidden-3-first-notes")
            try walk.press(walk.button("Показать ноты фразы 2"), "«Показать ноты»")
            try walk.need(walk.button("Спрятать снова"), "the way back after a try")
            walk.shot("hidden-4-check")
            try walk.press(walk.button("Спрятать снова"), "«Спрятать снова»")
            try walk.need(walk.button("Показать ноты фразы 2"), "the notes hidden again")
        }
    }
}
