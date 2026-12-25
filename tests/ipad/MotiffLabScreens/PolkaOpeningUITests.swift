import UIKit
import XCTest

/// Back at the instrument (canvas F-08, F-13, PS-07), by a musician's task: a piece opened again as it was left, begun
/// from its start instead and put back, and what «Повтор» offers when no place is chosen, on «К Элизе» worked at
/// (WorkedPiece) and on one with no phrases of one's own; and the one thing a new piece says of itself (B-01, B-02).
@MainActor
final class PolkaOpeningUITests: XCTestCase {
    func testThePieceAsOneLeftIt() throws { try opening(.light) }
    func testThePieceAsOneLeftItDark() throws { try opening(.dark) }

    func testRepeatOffersThePhrase() throws { try phrase(.light) }
    func testRepeatOffersThePhraseDark() throws { try phrase(.dark) }

    /// The line's offer in light and landscape, and its touch, are PolkaMissingUITests'.
    func testRepeatOffersTheLineDark() throws { try line(.dark) }

    func testTheBeginningComesBack() throws { try beginning(.landscapeLeft) }
    func testTheBeginningComesBackPortrait() throws { try beginning(.portrait) }

    /// The first opening of a new piece (B-01, B-02): one observation on the strip's line; «Показать» marks the beginning
    /// and its returns in the notes, and its × takes the words and the marks away. The pencil's first-open line, due too, waits
    /// for the next opening (brief 4.2.14).
    private func beginning(_ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "opening-beginning-" + (orientation.isLandscape ? "land" : "port"), dark: false, test: self)
        walk.launch(["-ml-screens-reset", WalkLaunch.noObservation, "<false/>", "-motiff.hint.pencil.over", "<false/>"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        try walk.need(walk.said("Начало, похоже, ещё вернётся."), "the observation", timeout: 30)
        XCTAssertFalse(walk.said("фразы ставят карандашом").exists, "one hint at a time")
        walk.shot("opening-3-beginning")
        try walk.press(walk.button("Показать"), "«Показать»")
        // The page's own answer that it draws the marks (ScreensHook), not only the app's word that it asked for them.
        try walk.until("the beginning's marks seen in the notes") { $0.span("ring") != nil }
        walk.shot("opening-4-beginning-shown")
        try walk.press(walk.button(beginning: "Скрыть."), "the observation's ×")
        try walk.until("the marks gone") { $0.span("ring") == nil }
        XCTAssertFalse(walk.button("Показать").exists)
    }

    /// The second phrase left by the left hand alone and slower: all of it is there again, silent, with one way to the
    /// piece's start and then one way back.
    private func opening(_ look: ScreensLook) throws {
        try WorkedPiece.journey("opening", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            let hand = PieceControls(walk: walk).hand("left")
            try walk.see("the hands ready with the sound", timeout: 30) { hand.isEnabled }
            try walk.press(hand, "the left hand")
            try walk.see("the left hand alone") { hand.isSelected }
            try walk.press(walk.tempo(), "the tempo's «Скорость»")
            try walk.press(walk.button("70 %"), "the preset «70 %»")
            walk.outside()

            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try walk.press(walk.button("Продолжить: К Элизе"), "«Продолжить» on «Недавние»", timeout: 10)
            try walk.need(walk.said("Как вы оставили"), "the strip of the piece as it was left", timeout: 20)
            try walk.until("the place back, silent", timeout: 20) {
                $0.ready && $0.span("sel") == WorkedPiece.second && !$0.on("playing")
            }
            try walk.see("the left hand and the speed back", timeout: 30) {
                hand.isSelected && walk.tempo().value as? String == "70 %"
            }
            walk.shot("opening-1-as-left")

            try walk.press(walk.button("С начала пьесы"), "«С начала пьесы»")
            try walk.need(walk.button("Вернуть прежнее"), "«Вернуть прежнее»")
            try walk.until("no place, the red line at the piece's start, still silent") {
                $0.span("sel") == nil && $0.int("tick") == 0 && !$0.on("playing")
            }
            walk.shot("opening-2-from-start")
            try walk.press(walk.button("Вернуть прежнее"), "«Вернуть прежнее»")
            try walk.until("the place and the red line back") {
                $0.span("sel") == WorkedPiece.second && $0.int("tick") == WorkedPiece.second.lowerBound && !$0.on("playing")
            }
        }
    }

    /// The cursor stands in «тема» with no place chosen: «Повтор» offers that phrase, and its touch makes it the place,
    /// the repeat lit and nothing sounding. With the cursor led past the last phrase it offers the line instead (#1173).
    private func phrase(_ look: ScreensLook) throws {
        try WorkedPiece.journey("no-place", look, of: self) { piece in
            let walk = piece.walk
            try walk.press(walk.button("Повтор места. Место не выбрано"), "«Повтор» with no place", timeout: 30)
            let choose = try walk.need(walk.button(beginning: "Выбрать фразу 1"), "«Выбрать фразу 1» in the strip")
            walk.shot("no-place-1-phrase")
            try walk.press(choose, "«Выбрать фразу 1»")
            try chosenSilently("the phrase", walk) { $0 == WorkedPiece.theme }

            // Bar 26 is on the first pages in landscape alone.
            guard look.wide else { return }
            try walk.press(walk.button("Снять место"), "«Снять место»")
            try WorkedPiece.spot(of: 26, at: 0.3, walk).tap()
            let touched = try walk.until("the red line past the phrases, no place") {
                $0.span("sel") == nil && ($0.int("tick") ?? 0) > WorkedPiece.themeAgain.upperBound
            }.int("tick") ?? 0
            try walk.press(walk.button("Повтор места. Место не выбрано"), "«Повтор» past the phrases")
            try walk.press(walk.button(beginning: "Выбрать строку"), "«Выбрать строку N–M»")
            try chosenSilently("the line with the red line's note", walk) { $0.contains(touched) }
        }
    }

    /// What «Повтор» offered became the place: the repeat lit, no music started.
    private func chosenSilently(_ what: String, _ walk: Walk, _ place: (Range<Int>) -> Bool) throws {
        try walk.until("\(what) the place, the repeat on") { $0.span("sel").map(place) == true && $0.on("loop") }
        walk.pause(1)
        try walk.until("still silent", timeout: 1) { !$0.on("playing") }
    }

    private func line(_ look: ScreensLook) throws {
        try WorkedPiece.launched("no-place-line", look, of: self) { walk in
            try walk.openFurElise()
            try WorkedPiece.soundReady(walk)
            try walk.press(walk.button("Повтор места. Место не выбрано"), "«Повтор» with no place", timeout: 30)
            try walk.need(walk.button(beginning: "Выбрать строку"), "«Выбрать строку N–M» in the strip")
            walk.shot("no-place-2-line")
        }
    }
}
