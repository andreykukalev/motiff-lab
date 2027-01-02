import UIKit
import XCTest

/// Andrei's acceptance tests of milestone 04a on the shelf with the place in the middle (tests 1, 2 and 4 of
/// «Тесты сборки 1.26», #1217, #1200 and #1220; canvas PS-01…PS-05, P-01, R-01), as far as the simulator can walk them: a phrase taken from the
/// middle, the hand and the phrase changed while the music plays, a piece with no phrases, a recording's shelf of its own. The metronome and the ramp (test 3, #1218) are PolkaAcceptanceUITests', the segment of a recording and its rounds
/// PolkaRecordingUITests'. In portrait and in half the screen the first two are walked with the pictures (test 10, #1219); where the groups stand at every
/// width is PolkaShelfLayoutTests'.
@MainActor
final class PolkaPlaceInTheMiddleUITests: XCTestCase {
    func testAPhraseTakenFromTheMiddle() throws { try taken(.light) }
    func testAPhraseTakenFromTheMiddleDark() throws { try taken(.dark) }
    func testAPhraseTakenFromTheMiddleInHalfTheScreen() throws { try taken(.half) }

    func testTheHandAndThePhraseChangeWhileItPlays() throws { try changed(.light) }
    func testTheHandAndThePhraseChangeWhileItPlaysDark() throws { try changed(.dark) }
    func testTheHandAndThePhraseChangeWhileItPlaysInHalfTheScreen() throws { try changed(.half) }

    /// Test 1: the phrase under the red line stands in the middle, dashed, and follows a touch of the notes; taken, it is
    /// the place and nothing beside it moves; its panel opens by «^», without the metronome and its count (behavior.md, «Отсчёт и метроном»).
    private func taken(_ look: ScreensLook) throws {
        try WorkedPiece.journey("middle-taken", look, of: self) { piece in
            let walk = piece.walk, offer = walk.element(id: "ml-place-offer")
            try walk.see("the first phrase offered") { offer.exists && offer.label.hasPrefix("Фраза 1") }
            walk.shot("middle-1-offered")
            try WorkedPiece.spot(of: 6, at: 0.1, walk).tap()
            try walk.see("the phrase touched offered") { offer.label.hasPrefix("Фраза 2") }
            try walk.until("nothing chosen by the touch") { $0.span("sel") == nil }

            let before = beside(walk)
            try walk.press(offer, "the phrase in the middle")
            try piece.chosen(WorkedPiece.second)
            XCTAssertEqual(beside(walk), before, "nothing beside the place has moved")
            walk.shot("middle-2-taken")

            try PieceControls(walk: walk).placePanel { panel in
                XCTAssertFalse(panel.switches["Метроном"].exists, "no metronome in the place's panel")
                XCTAssertFalse(panel.switches["Отсчёт"].exists, "nor its count")
                walk.shot("middle-3-panel")
            }
            try walk.press(walk.button("Снять место"), "the place's cross")
            try walk.until("no place") { $0.span("sel") == nil }
            try walk.see("the phrase offered again") { offer.exists && offer.label.hasPrefix("Фраза 2") }
        }
    }

    /// Test 2: the second phrase round at 0.75 of the tempo, each hand alone by one touch, the third phrase, which has a long name, by its
    /// arrow and the fourth by the same: the sound goes on, the hand and the speed stay, the arrow stays under the finger.
    private func changed(_ look: ScreensLook) throws {
        try WorkedPiece.journey("middle-playing", look, of: self) { piece in
            let walk = piece.walk, controls = PieceControls(walk: walk)
            try piece.chooseThird()
            try controls.name("Возвращение темы")
            try piece.previous(WorkedPiece.second)
            try controls.speed(.threeQuarters)
            try piece.play()
            for name in ["left", "right"] {
                try walk.press(controls.hand(name), "the hand «\(name)»")
                try walk.see("the hand «\(name)» alone") { controls.hand(name).isSelected && !controls.hand("both").isSelected }
                try walk.until("the phrase sounds on") { $0.on("playing") && $0.on("loop") && $0.span("sel") == WorkedPiece.second }
            }
            walk.shot("middle-4-playing", settle: 0)

            let before = beside(walk)
            for place in [WorkedPiece.third, WorkedPiece.themeAgain] {
                try piece.next(place)
                try walk.until("the phrase \(place) sounds round") {
                    $0.on("playing") && $0.on("loop") && $0.span("sel") == place && place.contains($0.int("tick") ?? -1)
                }
                XCTAssertTrue(controls.hand("right").isSelected, "the right hand still")
                XCTAssertEqual(walk.tempo().value as? String, PieceTempo.threeQuarters.spoken)
                XCTAssertEqual(beside(walk), before, "the arrow and the buttons where they were")
                if place == WorkedPiece.third { walk.shot("middle-5-long-name", settle: 0) }
            }
            let back = walk.button("Предыдущая фраза").value as? String
            XCTAssertTrue(back?.hasPrefix("Фраза 3") == true, "the arrow back says where it leads: \(back ?? "nothing")")
            try piece.pause()
        }
    }

    /// Test 1, steps 6–8: with no phrases the line under the red line is offered; an arrow only says why it leads nowhere; a note of
    /// another line touched, that line is offered, and taken it is the place.
    func testAPieceWithNoPhrases() throws {
        try WorkedPiece.untouched("middle-no-phrases", of: self) { walk in
            let offer = walk.element(id: "ml-place-offer")
            try walk.see("the first line offered") { offer.exists && offer.label.hasPrefix("Строка") }
            let first = offer.label
            try walk.press(walk.button(beginning: "Назад. "), "the arrow back, on the first page")
            try walk.need(walk.element("Дальше некуда"), "why it leads nowhere")
            try walk.until("nothing else changed") { $0.span("sel") == nil && $0.int("tick") == 0 && !$0.on("playing") }
            XCTAssertEqual(offer.label, first)

            try WorkedPiece.spot(of: 10, at: 0.3, walk).tap()
            let line = try walk.until("the red line in bar 10") { ($0.int("tick") ?? 0) > 0 }.int("tick") ?? 0
            try walk.see("its line offered") { offer.exists && offer.label.hasPrefix("Строка") && offer.label != first }
            try walk.press(offer, "the line in the middle")
            try walk.until("that line the place") { $0.span("sel").map { $0.contains(line) && $0.lowerBound > 0 && $0.count > 720 } == true }
        }
    }

    /// Test 4: a recording has a shelf of its own («Одна полка на ноты и PDF, у записи своя»): as in the notes the sound and the repeat
    /// begin it and the segment taken is in the exact middle, the speed after it; no hands and no metronome.
    func testARecordingsShelfIsItsOwn() throws {
        try WorkedPiece.launched("middle-recording", .light, of: self, ["-ml-screens-materials"]) { walk in
            try walk.openNotesWithRecording()
            try WorkedPiece.soundReady(walk)
            @MainActor func begins(_ sound: XCUIElement, _ again: XCUIElement) throws {
                let first = try walk.settled(sound, "the sound").frame, next = try walk.settled(again, "the repeat").frame
                XCTAssertLessThan(first.minX, 48, "the sound begins the shelf")
                XCTAssertTrue((0...48).contains(next.minX - first.maxX), "the repeat right after it: \(first), \(next)")
            }
            try begins(walk.button("Слушать пьесу"), walk.button(beginning: "Повтор"))
            try walk.chooseRecording()
            _ = try walk.drawSegment()
            try begins(walk.element(id: "ml-recording-play"), walk.element(id: "ml-recording-loop"))
            let middle = try walk.settled(walk.element(id: "ml-region"), "the segment in the bar").frame
            XCTAssertEqual(middle.midX, walk.app.windows.firstMatch.frame.midX, accuracy: 1, "the segment in the middle")
            XCTAssertGreaterThanOrEqual(walk.element(id: "ml-recording-speed").frame.minX, middle.maxX, "the speed after it")
            for name in ["ml-hand-left", "ml-hand-both", "ml-hand-right", "ml-metronome"] {
                XCTAssertFalse(walk.element(id: name).exists, "a recording has no «\(name)»")
            }
            walk.shot("middle-6-recording")
        }
    }

    /// Where what stands beside the place is: the hands, the arrow on, the metronome, the speed and «Инструменты».
    private func beside(_ walk: Walk) -> [CGRect] {
        [walk.element(id: "ml-hand-left"), arrowOn(walk), walk.element(id: "ml-metronome"), walk.tempo(),
         walk.element(id: "ml-falling"), walk.element(id: "ml-tools")].map(\.frame)
    }

    /// The arrow on, by whichever the arrows go: the pages, or the phrases.
    private func arrowOn(_ walk: Walk) -> XCUIElement {
        let phrase = walk.button("Следующая фраза")
        return phrase.exists ? phrase : walk.button(beginning: "Вперёд")
    }
}
