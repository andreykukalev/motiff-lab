import UIKit
import XCTest

/// The labels of приёмы (kit rules, «Метки приёмов»; canvas T-01…T-05), on «К Элизе» worked at (WorkedPiece): the
/// arpeggios of two phrases get one label, the library lists its places, two of them stand side by side and the label is
/// walked from place to place; and the menu of a label's sign on the sheet, in a journey of its own, since it starts by a
/// touch of the sheet.
@MainActor
final class PolkaLabelsUITests: XCTestCase {
    private static let label = "арпеджио"

    func testOneTechniqueInSeveralPlaces() throws { try places(.light) }
    func testOneTechniqueInSeveralPlacesDark() throws { try places(.dark) }

    func testTheMenuOfASign() throws { try sign(.light) }
    func testTheMenuOfASignDark() throws { try sign(.dark) }

    private func places(_ look: ScreensLook) throws {
        try WorkedPiece.journey("labels", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try write(piece, pictured: true)
            // The second place takes the label from the names used last.
            try piece.next(WorkedPiece.third)
            try piece.next(WorkedPiece.themeAgain)
            try openPicker(piece)
            try walk.press(walk.button(Self.label), "the label used last")
            // Taken off by its chip, it is brought back from the same window.
            try walk.press(walk.button(Self.label), "the label taken off by its chip")
            try walk.press(walk.button("Вернуть"), "«Вернуть» in the labels' window")
            try walk.see("the label back on the place") { walk.button(Self.label).isSelected }
            walk.shot("labels-3-second-place")
            walk.outside()
            try labelled(piece)

            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            try piece.section("Метки приёмов")
            let rows = walk.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "К Элизе, ", "такт"))
            try walk.need(rows.element(boundBy: 1), "the label's two places", timeout: 15)
            walk.shot("labels-4-library", settle: 2)
            try walk.press(walk.button("Выбрать два места рядом"), "«Выбрать два места рядом»")
            try walk.press(rows.element(boundBy: 0), "the first place")
            try walk.press(rows.element(boundBy: 1), "the second place")
            try walk.press(walk.button("Показать рядом"), "«Показать рядом»")
            try walk.need(walk.button(beginning: "Выбрать место: "), "the two places side by side", timeout: 30)
            walk.shot("labels-5-beside", settle: 2)

            try walk.press(walk.button("Закрыть"), "the ×")
            try walk.press(walk.button("К списку мест с меткой «\(Self.label)»"), "«К списку» on the walk's line")
            try walk.press(walk.button("Идти по метке с первого места"), "«Идти по метке с первого места»", timeout: 10)
            try walk.until("the piece at the label's first place", timeout: 30) { $0.ready && $0.span("sel") == WorkedPiece.second }
            let next = walk.button(beginning: "Следующее место с меткой, ")
            try walk.need(next, "the walk's way on, with where it leads", timeout: 10)
            walk.shot("labels-6-walk")
            try walk.press(next, "the walk's way on")
            try piece.chosen(WorkedPiece.themeAgain)
        }
    }

    /// The third phrase, which starts with a bar, gets the label; its sign goes with its page and comes back with it (in
    /// portrait a turn goes down the wide page first, so the sign may take a second one), and a
    /// touch of the sign opens the menu beside it. The touch goes to VoiceOver's element of the sign, which lies where the
    /// page drew it.
    private func sign(_ look: ScreensLook) throws {
        try WorkedPiece.journey("label-menu", look, of: self) { piece in
            let walk = piece.walk
            try piece.chooseThird()
            try write(piece, pictured: false)
            let mark = walk.button(beginning: "Метка: \(Self.label)")
            try walk.need(mark, "the label's sign on the sheet")
            try walk.see("the sign as the page and as VoiceOver have it") { signs(walk) == 2 }
            try PieceControls(walk: walk).leaf(by: "pages")
            var turns = 0
            repeat {
                try walk.turnPage()
                walk.pause(1)
                turns += 1
            } while turns < 3 && signs(walk) == 2
            try walk.see("the sign gone with its page") { signs(walk) == 1 }
            for _ in 0..<turns { try walk.turnPage(back: true) }
            try walk.see("the sign back with its page") { signs(walk) == 2 }
            try walk.press(mark, "the label's sign on the sheet again")
            try walk.need(walk.element(id: "ml-label-menu"), "the sign's menu")
            walk.shot("label-menu")
            try walk.press(walk.button("Снять метку с этого места"), "«Снять метку с этого места»")
            try walk.need(walk.said("Метка снята"), "the notice of the label taken off")
            // Off its last place, the label is still offered.
            try openPicker(piece)
            try walk.need(walk.button(Self.label), "the label with no place in its window")
            XCTAssertFalse(walk.button(Self.label).isSelected, "and not on this one")
        }
    }

    /// The buttons XCTest lists for the label's one sign: VoiceOver's, there only while the sign is in view, and the
    /// page's own, listed always and at the same place wherever the notes are, so only their number tells.
    private func signs(_ walk: Walk) -> Int {
        walk.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Метка: \(Self.label)")).count
    }

    /// The place's panel names its label: the shelf has no sign of it.
    private func labelled(_ piece: WorkedPiece) throws {
        let row = piece.walk.element(id: "ml-place-label")
        try PieceControls(walk: piece.walk).placePanel { _ in
            try piece.walk.see("the label on the place") { (row.value as? String) == Self.label }
        }
    }

    /// «Метка приёма» from the place's panel.
    private func openPicker(_ piece: WorkedPiece) throws {
        let walk = piece.walk
        try walk.press(walk.element(id: "ml-place"), "the place's block")
        try walk.press(walk.element(id: "ml-place-label"), "«Метка приёма» in the place's panel")
        try walk.need(walk.element(id: "ml-label-picker"), "«Метка приёма» over the shelf")
    }

    /// The label written for the place, as the first of its name.
    private func write(_ piece: WorkedPiece, pictured: Bool) throws {
        let walk = piece.walk
        try openPicker(piece)
        let field = walk.app.textFields["Найти или написать свою метку"]
        try walk.press(field, "the label's field")
        field.typeText(Self.label)
        try walk.need(walk.button("Создать «\(Self.label)»"), "«Создать»")
        if pictured { walk.shot("labels-1-write") }
        try walk.press(walk.button("Создать «\(Self.label)»"), "«Создать»")
        walk.outside()
        try labelled(piece)
        if pictured { walk.shot("labels-2-on-the-sheet") }
    }
}
