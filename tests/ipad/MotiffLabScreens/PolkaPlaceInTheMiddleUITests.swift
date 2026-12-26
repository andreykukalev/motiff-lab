import UIKit
import XCTest

/// Andrei's acceptance tests of milestone 04a on the shelf with the place in the middle (tests 1, 2 and 4 of
/// «Тесты сборки 1.26», #1217, #1200 and #1220; canvas PS-01…PS-05, P-01, R-01), as far as the simulator can walk them: a phrase taken from the
/// middle, the hand and the phrase changed while the music plays, a piece with no phrases, a recording's shelf beside the
/// notes'. The metronome and the ramp (test 3, #1218) are PolkaAcceptanceUITests', the segment of a recording and its rounds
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
    /// the place and nothing beside it moves; its panel opens by «^», with the count and without the metronome.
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
                XCTAssertTrue(panel.switches["Отсчёт"].exists, "the count is there")
                walk.shot("middle-3-panel")
            }
            try walk.press(walk.button("Снять место"), "the place's cross")
            try walk.until("no place") { $0.span("sel") == nil }
            try walk.see("the phrase offered again") { offer.exists && offer.label.hasPrefix("Фраза 2") }
        }
    }

    /// Test 2: the second phrase round at 70 %, each hand alone by one touch, the third phrase, which has a long name, by its
    /// arrow and the fourth by the same: the sound goes on, the hand and the speed stay, the arrow stays under the finger.
    private func changed(_ look: ScreensLook) throws {
        try WorkedPiece.journey("middle-playing", look, of: self) { piece in
            let walk = piece.walk, controls = PieceControls(walk: walk)
            try piece.chooseThird()
            try controls.name("Возвращение темы")
            try piece.previous(WorkedPiece.second)
            try controls.speed(70)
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
                XCTAssertEqual(walk.tempo().value as? String, "70 %")
                XCTAssertEqual(beside(walk), before, "the arrow and the buttons where they were")
                if place == WorkedPiece.third { walk.shot("middle-5-long-name", settle: 0) }
            }
            let back = walk.button("Предыдущая фраза").value as? String
            XCTAssertTrue(back?.hasPrefix("Фраза 3") == true, "the arrow back says where it leads: \(back ?? "nothing")")
            try piece.pause()
        }
    }

    /// «Стр. | Фразы» (IN-19…IN-21, #1414): the arrows turn the pages until «Фразы» is chosen; neither the choice nor a turn moves the
    /// place or the cursor, and the choice is there when the piece is opened again.
    func testTheArrowsTurnPagesOrPhrases() throws {
        try WorkedPiece.journey("middle-leaf", .light, of: self) { piece in
            let walk = piece.walk, pages = walk.element(id: "ml-leaf-pages"), phrases = walk.element(id: "ml-leaf-phrases")
            try walk.see("«Стр.» chosen first") { pages.isSelected && !phrases.isSelected }
            XCTAssertTrue(walk.button("Назад. Дальше некуда").exists, "the first page")
            let line = walk.element(id: "ml-strip")
            try walk.press(line, "the piece's line")
            try walk.need(walk.said("Страницы 1–2 из"), "the pages in view on the open line (IN-20b)")
            line.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
            try walk.see("the last page, touched on the line") { walk.button("Вперёд. Дальше некуда").exists }
            walk.shot("middle-6-pages-open")
            try walk.until("no place, the cursor where it was") { $0.span("sel") == nil && $0.int("tick") == 0 }
            try walk.press(walk.button(beginning: "Вернуться к курсору"), "«Вернуться к курсору»")
            try walk.see("the first page again") { walk.button("Назад. Дальше некуда").exists }
            try walk.press(walk.button("Вперёд"), "the arrow to the next page")
            try walk.see("the arrow back leads to the first page") { walk.button("Назад").value as? String == "страница 1" }
            try walk.until("no place, the cursor where it was") { $0.span("sel") == nil && $0.int("tick") == 0 }
            walk.shot("middle-7-pages")

            try walk.press(phrases, "«Фразы»")
            try walk.see("the arrows by phrases, the page as it was") {
                phrases.isSelected && walk.button("Следующая фраза").exists && (walk.element(id: "ml-strip").value as? String)?.contains("стр. 1") == false
            }
            try piece.next(WorkedPiece.second)
            walk.shot("middle-8-phrases")

            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.openNotes("К Элизе")
            try walk.until("the piece again", timeout: 30) { $0.screen == "score" && $0.ready }
            // The line stands open as the piece was left, without the choice, until a place is chosen (E-leaf-9).
            try piece.next(WorkedPiece.third)
            try walk.see("«Фразы» kept for the piece") { phrases.isSelected }
        }
    }

    /// Test 1, steps 6–8: with no phrases the line under the red line is offered; the arrows turn the pages; a note of
    /// another line touched, that line is offered, and taken it is the place.
    func testAPieceWithNoPhrases() throws {
        try WorkedPiece.untouched("middle-no-phrases", of: self) { walk in
            let offer = walk.element(id: "ml-place-offer")
            try walk.see("the first line offered") { offer.exists && offer.label.hasPrefix("Строка") }
            let first = offer.label
            XCTAssertFalse(walk.element(id: "ml-leaf-phrases").exists, "nothing to choose with no phrases")
            try walk.press(walk.button("Вперёд"), "the arrow to the next page")
            try walk.press(walk.button("Назад"), "the arrow back")
            try walk.need(walk.button("Назад. Дальше некуда"), "the first page again")
            try walk.until("nothing else changed") { $0.span("sel") == nil && $0.int("tick") == 0 && !$0.on("playing") }
            XCTAssertEqual(offer.label, first)

            try WorkedPiece.spot(of: 10, at: 0.3, walk).tap()
            let line = try walk.until("the red line in bar 10") { ($0.int("tick") ?? 0) > 0 }.int("tick") ?? 0
            try walk.see("its line offered") { offer.exists && offer.label.hasPrefix("Строка") && offer.label != first }
            try walk.press(offer, "the line in the middle")
            try walk.until("that line the place") { $0.span("sel").map { $0.contains(line) && $0.lowerBound > 0 && $0.count > 720 } == true }
        }
    }

    /// Test 4: a recording's sound, repeat, arrows and speed stand where the notes have them, the segment's ends in place
    /// of the hands, no metronome.
    func testARecordingsShelfStandsAsTheNotes() throws {
        try WorkedPiece.launched("middle-recording", .light, of: self, ["-ml-screens-materials"]) { walk in
            try walk.openNotesWithRecording()
            try WorkedPiece.soundReady(walk)
            let notes = try groups(walk, play: "Слушать пьесу")
            let hands = walk.element(id: "ml-hand-left").frame.union(walk.element(id: "ml-hand-right").frame)
            try walk.chooseRecording()
            let recording = try groups(walk, play: "Слушать запись")
            for (name, frame) in notes {
                XCTAssertEqual(recording[name]?.midX ?? 0, frame.midX, accuracy: 1, "\(name) where the notes have it")
                XCTAssertEqual(recording[name]?.midY ?? 0, frame.midY, accuracy: 1, name)
            }
            for end in ["Отсюда", "Досюда"] {
                XCTAssertTrue(hands.insetBy(dx: -8, dy: -8).contains(walk.button(end).frame), "«\(end)» in place of the hands")
            }
            XCTAssertFalse(walk.element(id: "ml-metronome").exists, "a recording has no metronome")
            walk.shot("middle-6-recording")
        }
    }

    /// Where what stands beside the place is: the hands, the arrow on, the metronome, the speed and «Инструменты».
    private func beside(_ walk: Walk) -> [CGRect] {
        [walk.element(id: "ml-hand-left"), arrow(walk, "Следующ", or: "Вперёд"), walk.element(id: "ml-metronome"), walk.tempo(),
         walk.element(id: "ml-falling"), walk.element(id: "ml-tools")].map(\.frame)
    }

    /// An arrow of the shelf, by a phrase's or a segment's name or by a page's.
    private func arrow(_ walk: Walk, _ name: String, or page: String) -> XCUIElement {
        walk.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", name, page)).firstMatch
    }

    /// The groups the notes' shelf and a recording's both have, by their names here.
    private func groups(_ walk: Walk, play: String) throws -> [String: CGRect] {
        try ["the sound": walk.button(play), "the repeat": walk.button(beginning: "Повтор"), "the arrow back": arrow(walk, "Предыдущ", or: "Назад"),
             "the arrow on": arrow(walk, "Следующ", or: "Вперёд"), "the speed": walk.tempo()]
            .mapValues { try walk.settled($0, "\(play): the shelf").frame }
    }
}
