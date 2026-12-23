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
            try walk.press(walk.element(id: "ml-label"), "«Метка»")
            try walk.press(walk.button(Self.label), "the label used last")
            walk.shot("labels-3-second-place")
            walk.outside()
            try walk.see("the label on the place") { (walk.element(id: "ml-label").value as? String) == Self.label }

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

            try walk.press(walk.button(beginning: "К списку"), "«К списку»")
            try walk.press(walk.button("Идти по метке с первого места"), "«Идти по метке с первого места»", timeout: 10)
            try walk.until("the piece at the label's first place", timeout: 30) { $0.ready && $0.span("sel") == WorkedPiece.second }
            try walk.need(walk.button("Следующее место с меткой"), "the walk's way on in the open strip", timeout: 10)
            walk.shot("labels-6-walk")
            try walk.touchInStrip("Следующее место с меткой")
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
            var turns = 0
            repeat {
                try walk.turnPage()
                walk.pause(1)
                turns += 1
            } while turns < 3 && signShown(walk)
            try walk.see("the sign gone with its page") { !signShown(walk) }
            for _ in 0..<turns { try walk.touchInStrip("Предыдущая страница") }
            try walk.press(mark, "the label's sign on the sheet again")
            try walk.need(walk.element(id: "ml-label-menu"), "the sign's menu")
            walk.shot("label-menu")
            try walk.press(walk.button("Снять метку с этого места"), "«Снять метку с этого места»")
            try walk.need(walk.said("Метка снята"), "the notice of the label taken off")
        }
    }

    /// Whether a sign of the label lies on the notes. By its place, not by its being in the tree: XCTest also lists the
    /// page's own button of the sign, which stays where the page has it when the notes go on.
    private func signShown(_ walk: Walk) -> Bool {
        let notes = walk.element(id: "ml-notes").frame
        let signs = walk.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Метка: \(Self.label)")).allElementsBoundByIndex
        return signs.compactMap { try? $0.snapshot().frame }.contains { notes.contains(CGPoint(x: $0.midX, y: $0.midY)) }
    }

    /// The label written for the place, as the first of its name.
    private func write(_ piece: WorkedPiece, pictured: Bool) throws {
        let walk = piece.walk
        try walk.press(walk.element(id: "ml-label"), "«Метка»")
        try walk.press(walk.button("Найти или написать свою метку"), "«Найти или написать свою метку»")
        let field = walk.app.textFields["Найти или написать свою метку"]
        try walk.press(field, "the label's field")
        field.typeText(Self.label)
        try walk.need(walk.button("Создать «\(Self.label)»"), "«Создать»")
        if pictured { walk.shot("labels-1-write") }
        try walk.press(walk.button("Создать «\(Self.label)»"), "«Создать»")
        try walk.press(walk.button("Закрыть"), "the dialog's close")
        try walk.see("the label on the place") { (walk.element(id: "ml-label").value as? String) == Self.label }
        if pictured { walk.shot("labels-2-on-the-sheet") }
    }
}
