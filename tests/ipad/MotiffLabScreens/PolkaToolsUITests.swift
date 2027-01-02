import UIKit
import XCTest

/// The tools of a place (canvas B-06, IN-05 to IN-11, B-09, B-22, B-41, B-45, B-49, B-92, B-107, O-01, O-04), each by a musician's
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

    func testTheHarmonyOfAPlaceAndAnOwnChord() throws { try harmony(.light) }
    func testTheHarmonyOfAPlaceAndAnOwnChordDark() throws { try harmony(.dark) }

    func testHelpWithReadingAndFingers() throws { try reading(.light) }
    func testHelpWithReadingAndFingersDark() throws { try reading(.dark) }

    func testAPhraseWithItsNotesHidden() throws { try hidden(.light) }
    func testAPhraseWithItsNotesHiddenDark() throws { try hidden(.dark) }

    private func lanes(_ look: ScreensLook) throws {
        try WorkedPiece.journey("lanes", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try walk.press(walk.element(id: "ml-falling"), "«Падающие ноты» on the shelf")
            try walk.need(walk.element(id: "ml-lanes"), "the panel at the foot", timeout: 10)
            try walk.see("the lanes drawn", timeout: 20) { walk.button("Сколько тактов видно: больше").isEnabled }
            walk.shot("lanes-1-keyboard", settle: 2)
            try piece.play()
            walk.shot("lanes-2-playing", settle: 1)
            try Rounds(walk: walk, place: WorkedPiece.second).unbroken(2)
            try piece.pause()
            try leadLanes(walk)
            try walk.press(walk.button("Сколько тактов видно: больше"), "a bar more")
            try walk.press(walk.button("Сколько октав видно: больше"), "an octave more")
            walk.shot("lanes-3-scale")
            try walk.press(walk.button("Ритм двух рук"), "«Ритм двух рук»")
            try walk.need(walk.said("Ритм места двумя строками"), "the two hands' rhythm")
            walk.shot("lanes-4-hands", settle: 2)
            try walk.press(walk.button("Закрыть"), "the ×")
            try piece.chosen(WorkedPiece.second)
        }
    }

    /// The falling notes led down by the finger while the sound is paused: the music goes on under it, inside the place,
    /// and stays where it was let go (#1119).
    private func leadLanes(_ walk: Walk) throws {
        let before = walk.probe()?.int("tick") ?? 0
        // Over the line of the sound: the frame of «ml-lanes» as the system tells it is the row's over the lanes alone.
        let line = try walk.need(walk.element(id: "ml-lanes-sound"), "the line of the sound").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
        line.withOffset(CGVector(dx: 0, dy: -200)).press(forDuration: 0.1, thenDragTo: line.withOffset(CGVector(dx: 0, dy: -80)))
        try walk.until("the music further on than \(before), inside the place, paused") { probe in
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
            try walk.need(walk.element(id: "ml-chords-switch"), "«Аккорды места»", timeout: 10)
            try walk.need(walk.element(id: "ml-panel").descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "такт ")).firstMatch,
                          "the place's chords by bars", timeout: 10)
            walk.shot("chords-1-panel")
            try piece.turn("Аккорды места", on: true)
            try piece.play()
            try walk.need(walk.element(beginning: "сейчас, "), "the chord that sounds")
            walk.shot("chords-2-playing")
            try piece.pause()
            try piece.turn("Аккорды места", on: false)
        }
    }

    /// What the place's harmony is, and a chord of one of its bars said otherwise (canvas TL-01, B-03, B-18, O-05).
    private func harmony(_ look: ScreensLook) throws {
        try WorkedPiece.journey("harmony", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try piece.tools()
            walk.shot("harmony-1-tools", settle: 1)
            // The tools are open: their button would close them.
            try piece.pressInPanel("Гармония и строение")
            try walk.need(walk.element(id: "ml-harmony"), "«Гармония и строение»")
            let correct = walk.element(id: "ml-correct-chord")
            try walk.need(correct, "the way to a chord", timeout: 15)
            walk.shot("harmony-2-place", settle: 1)
            try WorkedPiece.show(correct, walk)
            try walk.press(correct, "«Поправить аккорд»")
            let sheet = walk.element(id: "ml-own-chord")
            if !sheet.waitForExistence(timeout: 2) {
                walk.shot("harmony-3-bars")
                // The list stands over the panel, whose chords are buttons by the same words.
                let bars = walk.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "такт ")).allElementsBoundByIndex
                try walk.press(XCTUnwrap(bars.last { $0.isHittable }, "the bars of the place"), "a bar of the place")
            }
            try walk.need(sheet, "the sheet of its chord")
            walk.shot("harmony-4-chord", settle: 1)
            try walk.press(walk.element(id: "ml-own-chord-put"), "the chord set")
            walk.shot("harmony-5-set", settle: 2)
        }
    }

    /// The third phrase read: its notes named on the sheet, its signs explained, and fingers suggested for it and
    /// kept as the musician's own.
    private func reading(_ look: ScreensLook) throws {
        try WorkedPiece.journey("reading", look, of: self) { piece in
            let walk = piece.walk
            try piece.chooseThird()
            try piece.tool("Помощь в чтении")
            try piece.turn("Показывать в нотах", on: true)
            walk.shot("reading-1-names", settle: 2)
            try piece.pressInPanel("Знаки")
            let signs = walk.element(id: "ml-panel").buttons.matching(NSPredicate(format: "label CONTAINS %@", "такт"))
            try walk.need(signs.firstMatch, "the signs of the place", timeout: 10)
            walk.shot("reading-2-signs")
            // Test 3 of build 1.30: closed, the same button brings the same tool back, at what it does now, the names; pressed once more,
            // it closes it.
            try piece.closePanel()
            try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
            let names = walk.element(id: "ml-panel").switches["Показывать в нотах"]
            try walk.see("the tool unfolded as it was, its names on", timeout: 10) { names.exists && names.value as? String == "1" }
            try walk.press(walk.element(id: "ml-tools"), "«Инструменты» again")
            try walk.see("the panel closed by its button") { !walk.element(id: "ml-panel").exists }

            try piece.tool("Помощь в чтении")
            try piece.pressInPanel("Пальцы")
            try walk.need(walk.said("Меньше перемещений"), "the ways to finger the place", timeout: 15)
            walk.shot("reading-3-fingers", settle: 2)
            try piece.turn("Показывать в нотах", on: true)
            walk.shot("reading-4-digits", settle: 1)
            try walk.press(walk.said("Больше перемещений"), "the other way, the panel open")
        }
    }

    /// The second phrase from memory: its notes hidden, one hint taken, the notes open for the check and hidden again.
    private func hidden(_ look: ScreensLook) throws {
        try WorkedPiece.journey("hidden", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try piece.tool("Спрятать ноты")
            try walk.need(piece.inPanel("Показать ноты"), "the panel still open, its card the way back")
            for button in ["ml-falling", "ml-tools", "ml-ask"] {
                try walk.need(walk.element(id: button), "the shelf as it was")
            }
            let place = walk.element(id: "ml-place"), bar = walk.element("такт 6")
            @MainActor func hidden(_ on: Bool, _ what: String) throws {
                // The engraved notes are no elements of VoiceOver's: the app's own bars say what is hidden (#1229, E-closed-15).
                try walk.see("\(what): said by the place and by bar 6") {
                    place.label.contains("ноты спрятаны") == on && (bar.value as? String == "Ноты спрятаны") == on
                }
            }
            try hidden(true, "the notes hidden")
            walk.shot("hidden-1")
            let first = walk.element(id: "ml-hidden-hint-firstNote")
            try walk.press(walk.element(id: "ml-hints"), "«Подсказка» on the shelf")
            try walk.press(first, "«Первая нота каждой руки»", timeout: 10)
            try walk.see("the hint taken") { (first.value as? String)?.contains("взята") == true }
            walk.shot("hidden-2-hints")
            walk.outside()
            try walk.see("the hints closed") { !first.exists }
            try hidden(true, "the notes hidden with the hint taken")
            walk.shot("hidden-3-first-notes")
            try piece.pressInPanel("Показать ноты")
            try hidden(false, "the notes open for the check")
            walk.shot("hidden-4-check")
            try piece.pressInPanel("Спрятать ноты")
            try hidden(true, "the notes hidden again")
        }
    }
}
