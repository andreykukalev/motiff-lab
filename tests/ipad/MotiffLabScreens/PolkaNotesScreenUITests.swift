import XCTest

/// The notes' screen with each of its panels, pictured to set beside the canvas's sheets before a build: in landscape and in portrait, light and
/// dark, the shelf with a place and with none, its panels away, the place's panel, the tempo's window, the metronome, the eye, «Инструменты», the
/// assistant, the pencil, the falling notes, «Ещё», sight-reading, and a long title. Only when the pictures are asked for. The dark ones go
/// first: the simulator is left light.
@MainActor
final class PolkaNotesScreenUITests: XCTestCase {
    func testDarkLandscape() throws { try pictured(.darkLandscape) }
    func testDarkPortrait() throws { try pictured(.dark) }
    func testLightLandscape() throws { try pictured(.light) }
    func testLightPortrait() throws { try pictured(.lightPortrait) }

    private func pictured(_ look: ScreensLook) throws {
        try Walk.picturesAsked()
        try WorkedPiece.journey("notes", look, of: self) { piece in
            let walk = piece.walk, controls = PieceControls(walk: walk)
            walk.shot("notes-01-no-place")
            try piece.next(WorkedPiece.second)
            walk.shot("notes-02-place")
            try away(walk, "notes-03-away")
            try controls.placePanel { _ in walk.shot("notes-04-place-panel") }
            try walk.press(walk.tempo(), "the shelf's tempo")
            walk.shot("notes-05-tempo")
            walk.outside()
            try controls.metronomePanel { _ in walk.shot("notes-06-metronome") }
            try eye(walk)
            try opened(walk, "ml-tools", "ml-panel", "notes-08-tools")
            try opened(walk, "ml-ask", "ml-assistant", "notes-09-assistant")
            try walk.press(walk.element(id: "ml-pencil"), "the pencil")
            try walk.need(walk.element(id: "ml-pencil-capsule"), "its tools")
            walk.shot("notes-10-pencil")
            try pencilAway(walk, controls)
            try opened(walk, "ml-falling", "ml-lanes", "notes-12-falling", settle: 2)
            try sightReading(walk, controls)
            try longTitle(walk)
        }
    }

    /// The panels put away by a touch of the paper, pictured, and brought back.
    private func away(_ walk: Walk, _ name: String) throws {
        let paper = SheetPaper(walk: walk)
        try paper.hide()
        walk.shot(name)
        try paper.show()
    }

    /// The panels away with the pencil on, whose sign is the way back to them.
    private func pencilAway(_ walk: Walk, _ controls: PieceControls) throws {
        let paper = SheetPaper(walk: walk)
        try paper.hide()
        walk.shot("notes-11-pencil-away")
        try walk.press(walk.element(id: "ml-pencil-sign"), "the pencil's sign")
        try walk.need(walk.element(id: "ml-pencil-capsule"), "its panel")
        try walk.press(walk.element(id: "ml-pencil-menu"), "«Меню» of the pencil")
        try paper.there("«Меню»")
        try controls.putPencilAway()
    }

    /// What a button of the shelf opens, pictured and closed by the same button.
    private func opened(_ walk: Walk, _ button: String, _ panel: String, _ name: String, settle: TimeInterval = 0.6) throws {
        let pressed = walk.element(id: button)
        try walk.press(pressed, button)
        try walk.need(walk.element(id: panel), "\(panel) of \(button)", timeout: 10)
        walk.shot(name, settle: settle)
        try walk.press(pressed, "\(button) again")
        try walk.see("\(button) no more lit") { !pressed.isSelected }
    }

    private func eye(_ walk: Walk) throws {
        let eye = walk.element(id: "ml-eye")
        try walk.press(eye, "the eye")
        try walk.see("the eye closed") { eye.isSelected }
        walk.shot("notes-07-eye")
        try walk.press(eye, "the eye again")
    }

    private func sightReading(_ walk: Walk, _ controls: PieceControls) throws {
        try walk.press(walk.button(Self.more), "«Ещё»")
        try walk.need(walk.button("Лентой"), "«Листать: лентой»")
        walk.shot("notes-13-more")
        try walk.press(walk.button(beginning: "Игра с листа"), "«Игра с листа»")
        try walk.settled(walk.element("Игра с листа"), "the sight-reading cover")
        walk.shot("notes-14-sight-reading")
        try controls.leaveSightReading()
    }

    /// The piece named longer than the top bar has room for, with the panels there and away.
    private func longTitle(_ walk: Walk) throws {
        try walk.press(walk.button(Self.more), "«Ещё»")
        try walk.press(walk.button("Сведения о пьесе"), "«Сведения о пьесе»")
        let title = walk.app.textFields["Название"]
        try walk.press(title, "the title's field")
        try walk.see("the title's field takes the keyboard") { title.value(forKey: "hasKeyboardFocus") as? Bool == true }
        title.typeText(", багатель ля минор, редакция для домашнего музицирования и концерта")
        try walk.press(walk.button("Сохранить сведения"), "«Сохранить сведения»")
        try walk.need(walk.element("Сохранено"), "that they are saved", timeout: 10)
        try walk.press(walk.button("Закрыть"), "the details' ×")
        try walk.need(walk.button("Библиотека"), "the piece still on the screen")
        walk.shot("notes-15-long-title", settle: 2)
        try away(walk, "notes-16-long-title-away")
    }

    private static let more = "Ещё: о пьесе, источники нот, настройки"
}
