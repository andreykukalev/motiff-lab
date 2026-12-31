import UIKit
import XCTest

/// The stack of pieces shown to a person, not a test of it: from piece to piece by the title in two touches, the first one
/// back at the bars chosen in it; «PDF» and the notes of one piece; a playlist made the stack in place of one saved nowhere.
/// Played at a person's pace on the pieces the app carries while the iPad workflow's `stack_video` records the simulator; runs
/// only when the runner has STACK_VIDEO (TEST_RUNNER_STACK_VIDEO=1). Its STACK-VIDEO lines say when each scene begins and
/// where and when each touch fell, in points and seconds since 1970, as a recording of the simulator shows no finger.
@MainActor
final class StackVideoUITests: XCTestCase {
    func testTheStack() throws {
        guard ProcessInfo.processInfo.environment["STACK_VIDEO"] == "1" else { throw XCTSkip("played only while it is recorded (STACK_VIDEO)") }
        try WorkedPiece.launched("stack-video", .light, of: self, ["-ml-screens-pdf-notes", "5"]) { walk in
            try prepare(walk)
            let window = walk.app.windows.firstMatch.frame
            print("STACK-VIDEO window \(window.width) \(window.height)")
            try pieceToPiece(walk)
            try pdfAndNotes(walk)
            try anotherStack(walk)
            say("end")
        }
    }

    /// Four pieces (the library takes «Пьеса с PDF» for its copy of Für Elise, whose notes it has), the playlist
    /// «Концерт» of two of them, and three on a stack saved nowhere.
    private func prepare(_ walk: Walk) throws {
        for piece in ["Менуэт", "Прелюдия", "Старинная"] {
            try walk.press(walk.button(beginning: "Классика, "), "«Классика»", timeout: 20)
            try walk.press(walk.button(beginning: piece), "«\(piece)» of «Классика»")
            try walk.press(walk.button("Библиотека"), "«Библиотека»", timeout: 30)
        }
        try put(["Прелюдия", "Старинная"], walk)
        try walk.press(walk.button("Сохранить плейлистом"), "«Сохранить плейлистом»")
        let name = walk.app.textFields.matching(NSPredicate(format: "value BEGINSWITH %@", "Стопка ")).firstMatch
        try walk.need(name, "the new playlist's name").coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 30) + "Концерт\n")
        try walk.need(walk.button(beginning: "Концерт, "), "the playlist «Концерт»")
        try walk.press(walk.button("Убрать все"), "«Убрать все»")
        try put(["Менуэт", "Прелюдия", "Пьеса с PDF"], walk)
    }

    /// The pieces put on the stack by their signs in «Все пьесы», then «Стопка».
    private func put(_ pieces: [String], _ walk: Walk) throws {
        try walk.press(walk.button(beginning: "Все пьесы, "), "«Все пьесы»")
        for piece in pieces {
            try walk.press(walk.button(beginning: "Добавить в стопку: " + piece), "the stack's sign of «\(piece)»")
        }
        try walk.press(walk.button(beginning: "Стопка, "), "«Стопка»")
    }

    private func pieceToPiece(_ walk: Walk) throws {
        say("scene 1")
        walk.pause(2)
        try open("Менуэт", walk)
        let from = try WorkedPiece.spot(of: 5, at: 0.04, walk), to = try WorkedPiece.spot(of: 6, at: 0.9, walk)
        say("touch \(from.screenPoint.x) \(from.screenPoint.y)")
        from.press(forDuration: 1, thenDragTo: to)
        let chosen = try walk.until("bars chosen") { $0.span("sel") != nil }.span("sel")
        walk.pause(2)
        try go(to: "Прелюдия", walk)
        try go(to: "Менуэт", walk)
        try walk.until("the bars chosen as they were left") { $0.span("sel") == chosen }
        walk.pause(1.5)
    }

    private func pdfAndNotes(_ walk: Walk) throws {
        say("scene 2")
        try go(to: "Пьеса с PDF", walk)
        for _ in 1...2 {
            try touch(walk.element(id: "ml-source-pdf"), "«PDF»", walk)
            try walk.until("the PDF", timeout: 20) { $0.screen == "pdf" && $0.ready }
            walk.pause(2)
            try touch(walk.element(id: "ml-source-notes"), "«Ноты»", walk)
            try walk.until("the notes", timeout: 20) { $0.screen == "score" && $0.ready }
            walk.pause(2)
        }
    }

    private func anotherStack(_ walk: Walk) throws {
        say("scene 3")
        try touch(walk.button("Библиотека"), "«Библиотека»", walk)
        walk.pause(1.5)
        try touch(walk.button(beginning: "Концерт, "), "the playlist «Концерт»", walk)
        walk.pause(1.5)
        try touch(walk.button("Сделать стопкой"), "«Сделать стопкой»", walk)
        walk.pause(3)
        try touch(walk.button(beginning: "Заменить стопку"), "«Заменить стопку»", walk)
        try walk.need(walk.said("Стопка заменена"), "what is told")
        walk.pause(3)
        try touch(walk.button(beginning: "Стопка, "), "«Стопка»", walk)
        walk.pause(2.5)
        // The stack before it, saved by itself: «Стопка 31 декабря».
        try touch(walk.button(beginning: "Стопка "), "the playlist the stack before became", walk)
        walk.pause(3)
    }

    /// Another piece by the title and its row, two touches.
    private func go(to piece: String, _ walk: Walk) throws {
        try touch(walk.element(id: "ml-piece-title"), "the title", walk)
        walk.pause(1.5)
        try open(piece, walk)
    }

    /// A piece by its row, until its notes are there in place of those shown last. The screens of the stack's other pieces
    /// are held behind the open one and stay in XCTest's tree, their titles beginning as the rows do (run 52885834681).
    private func open(_ piece: String, _ walk: Walk) throws {
        let before = walk.probe()?.int("piece")
        let row = walk.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND identifier != %@", piece, "ml-piece-title")).firstMatch
        try touch(row, "the row of «\(piece)»", walk)
        try walk.until("«\(piece)» on the screen", timeout: 30) { $0.screen == "score" && $0.ready && $0.int("piece") != before }
        walk.pause(2)
    }

    private func touch(_ control: XCUIElement, _ what: String, _ walk: Walk) throws {
        let frame = try walk.settled(control, what, timeout: 10).frame
        let place = walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY))
        say("touch \(frame.midX) \(frame.midY)")
        place.tap()
        say("touched")
    }

    private func say(_ words: String) {
        print("STACK-VIDEO \(Date().timeIntervalSince1970) \(words)")
    }
}
