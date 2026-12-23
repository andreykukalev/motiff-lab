import UIKit
import XCTest

/// Back at the instrument (canvas F-08, F-13, PS-07), by a musician's task: a piece opened again as it was left, begun
/// from its start instead and put back, and what «Повтор» offers when no place is chosen, on «К Элизе» worked at
/// (WorkedPiece) and on one with no phrases of one's own.
@MainActor
final class PolkaOpeningUITests: XCTestCase {
    func testThePieceAsOneLeftIt() throws { try opening(.light) }
    func testThePieceAsOneLeftItDark() throws { try opening(.dark) }

    func testRepeatOffersThePhrase() throws { try phrase(.light) }
    func testRepeatOffersThePhraseDark() throws { try phrase(.dark) }

    /// The line's offer in light and landscape, and its touch, are PolkaMissingUITests'.
    func testRepeatOffersTheLineDark() throws { try line(.dark) }

    /// The second phrase left by the left hand alone and slower: all of it is there again, silent, with one way to the
    /// piece's start and then one way back.
    private func opening(_ look: ScreensLook) throws {
        try WorkedPiece.journey("opening", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            let hand = walk.element(id: "ml-hand")
            try walk.see("the hand ready with the sound", timeout: 30) { hand.isEnabled }
            try walk.press(hand, "the hand")
            try walk.see("the left hand") { hand.label == "Руки: Левая. Сменить" }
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
                hand.label == "Руки: Левая. Сменить" && walk.tempo().value as? String == "70 %"
            }
            walk.shot("opening-1-as-left")

            try walk.press(walk.button("С начала пьесы"), "«С начала пьесы»")
            try walk.need(walk.button("Вернуть прежнее"), "«Вернуть прежнее»")
            try walk.until("no place, still silent") { $0.span("sel") == nil && !$0.on("playing") }
            walk.shot("opening-2-from-start")
            try walk.press(walk.button("Вернуть прежнее"), "«Вернуть прежнее»")
            try piece.chosen(WorkedPiece.second)
        }
    }

    /// The cursor stands in «тема» with no place chosen: «Повтор» offers that phrase, and its touch makes it the place.
    private func phrase(_ look: ScreensLook) throws {
        try WorkedPiece.journey("no-place", look, of: self) { piece in
            let walk = piece.walk
            try walk.press(walk.button("Повтор места. Место не выбрано"), "«Повтор» with no place", timeout: 30)
            let choose = try walk.need(walk.button(beginning: "Выбрать фразу 1"), "«Выбрать фразу 1» in the strip")
            walk.shot("no-place-1-phrase")
            try walk.press(choose, "«Выбрать фразу 1»")
            try piece.chosen(WorkedPiece.theme)
        }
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
