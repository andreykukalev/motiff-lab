import UIKit
import XCTest

/// The labels of приёмы (kit rules, «Метки приёмов»; canvas T-01…T-05), on «К Элизе» worked at (WorkedPiece): the
/// arpeggios of two phrases get one label, the library lists its places, two of them stand side by side and the label is
/// walked from place to place. The menu of a label's sign on the sheet is not here: the page alone knows where it drew the
/// sign, and VoiceOver's element for it stands beside it.
@MainActor
final class PolkaLabelsUITests: XCTestCase {
    private static let label = "арпеджио"

    func testOneTechniqueInSeveralPlaces() throws { try places(.light) }
    func testOneTechniqueInSeveralPlacesDark() throws { try places(.dark) }

    private func places(_ look: ScreensLook) throws {
        try WorkedPiece.journey("labels", look, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try write(piece)
            // The second place takes the label from the names used last.
            try piece.next(WorkedPiece.third)
            try piece.next(WorkedPiece.themeAgain)
            try walk.press(walk.element(id: "ml-label"), "«Метка»")
            try walk.press(walk.button(Self.label), "the label used last")
            walk.shot("labels-3-second-place")
            walk.outside()
            try walk.see("the label on the place") { (walk.element(id: "ml-label").value as? String) == Self.label }

            try walk.press(walk.button("Библиотека"), "«Библиотека»")
            if !look.wide { try walk.press(walk.button("Разделы"), "«Разделы»", timeout: 10) }
            try walk.press(walk.button(beginning: "Метки приёмов"), "«Метки приёмов»", timeout: 10)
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

    /// The label written for the place, as the first of its name.
    private func write(_ piece: WorkedPiece) throws {
        let walk = piece.walk
        try walk.press(walk.element(id: "ml-label"), "«Метка»")
        try walk.press(walk.button("Найти или написать свою метку"), "«Найти или написать свою метку»")
        let field = walk.app.textFields["Найти или написать свою метку"]
        try walk.press(field, "the label's field")
        field.typeText(Self.label)
        try walk.need(walk.button("Создать «\(Self.label)»"), "«Создать»")
        walk.shot("labels-1-write")
        try walk.press(walk.button("Создать «\(Self.label)»"), "«Создать»")
        try walk.press(walk.button("Закрыть"), "the dialog's close")
        try walk.see("the label on the place") { (walk.element(id: "ml-label").value as? String) == Self.label }
        walk.shot("labels-2-on-the-sheet")
    }
}
