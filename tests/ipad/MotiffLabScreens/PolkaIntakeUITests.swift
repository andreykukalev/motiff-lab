import UIKit
import XCTest

/// What comes into the library from outside (Workspace/PolkaIntake; version 2.0, stage 2; canvas B-149, B-150, B-152),
/// with the walk's file handed to the app as iPadOS hands one another app shared (`-ml-screens-incoming`,
/// RecordingSeed): a sound's file is asked where it goes and, added to a piece of the library, becomes one more
/// material of that piece, which opens on the recording; added as a new piece it opens as a piece of the recording
/// alone; «Отмена» leaves the library as it was; a protected track is refused in words, with what will do, and
/// nothing is made of it; and a video's sound is shown as a wave, a stretch of it is marked without a drag («Начало
/// здесь»), listened to, and only that stretch is added. Each asserts by the screen's names and the probe.
/// Landscape and portrait always; the pictures when they are asked for (SCREENS_DIR).
@MainActor
final class PolkaIntakeUITests: XCTestCase {
    func testASoundGoesToAPieceOfTheLibraryLandscape() throws { try toPiece(.landscapeLeft) }

    func testASoundGoesToAPieceOfTheLibraryPortrait() throws { try toPiece(.portrait) }

    func testASoundBecomesANewPieceAndCancelLeavesNothing() throws {
        try journey("new", .landscapeLeft, ["-ml-screens-reset", "-ml-screens-incoming", "sound"]) { walk in
            try walk.need(walk.element(id: "ml-intake"), "«Добавить запись»", timeout: 20)
            try walk.need(walk.said("Урок.wav"), "the file's name")
            try walk.see("the file read") { walk.element(id: "ml-intake-add").isEnabled }
            try walk.need(walk.said("копия останется на этом iPad"), "what is kept")
            XCTAssertFalse(walk.element(id: "ml-intake-to-piece").isEnabled, "no piece with notes to add it to yet")
            walk.shot("intake-new")
            try walk.press(walk.button("Добавить новой пьесой"), "the main button")
            try walk.until("the new piece open on its recording", timeout: 30) { $0.screen == "recording" && $0.ready }
            let titled = NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Запись", "Урок")
            try walk.need(walk.app.descendants(matching: .any).matching(titled).firstMatch, "the piece named by the file")
            try walk.need(walk.button("Библиотека"), "a piece of the recording alone: the way back is the library")
        }
        try journey("cancel", .landscapeLeft, ["-ml-screens-reset", "-ml-screens-incoming", "sound"]) { walk in
            try walk.need(walk.element(id: "ml-intake"), "«Добавить запись»", timeout: 20)
            try walk.press(walk.button("Отмена"), "«Отмена»")
            try walk.see("the dialog gone") { !walk.element(id: "ml-intake").exists }
            try walk.need(walk.button(beginning: "Für Elise"), "the library still empty: its first-launch page")
            XCTAssertFalse(walk.button(beginning: "Урок").exists, "no piece was made")
        }
    }

    func testAProtectedTrackIsRefusedInWordsLandscape() throws { try protected(.landscapeLeft) }

    func testAProtectedTrackIsRefusedInWordsPortrait() throws { try protected(.portrait) }

    func testTheStretchOfAVideosSoundLandscape() throws { try video(.landscapeLeft) }

    func testTheStretchOfAVideosSoundPortrait() throws { try video(.portrait) }

    // MARK: - Journeys

    private func journey(_ name: String, _ orientation: UIDeviceOrientation, _ arguments: [String], _ body: (Walk) throws -> Void) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-intake-\(name)-" + (orientation.isLandscape ? "land" : "port"), dark: false, test: self)
        walk.launch(arguments)
        defer { walk.app.terminate() }
        do {
            try body(walk)
        } catch {
            walk.failed("intake-\(name)")
            throw error
        }
    }

    /// B-149: «К пьесе в библиотеке» chosen, the piece named under it, the recording added and shown inside that piece.
    private func toPiece(_ orientation: UIDeviceOrientation) throws {
        try journey("piece", orientation, ["-ml-screens-reset", "-ml-screens-materials", "-ml-screens-incoming", "sound"]) { walk in
            try walk.need(walk.element(id: "ml-intake"), "«Добавить запись»", timeout: 30)
            try walk.need(walk.said("Куда"), "«Куда»")
            try walk.see("the file read") { walk.element(id: "ml-intake-add").isEnabled }
            try walk.press(walk.element(id: "ml-intake-to-piece"), "«К пьесе в библиотеке»")
            let piece = try walk.need(walk.element(id: "ml-intake-piece"), "the piece the recording goes to")
            XCTAssertTrue(piece.label.contains("Пьеса с записью"), piece.label)
            // In the chosen row's card, under its words, before «Новой пьесой» (B-149; S16 of the 1.22 screen check).
            let row = walk.element(id: "ml-intake-to-piece").frame
            XCTAssertGreaterThan(piece.frame.minX, row.minX, "the piece stands under the row's words, past its circle")
            XCTAssertLessThan(piece.frame.maxX, row.maxX)
            XCTAssertGreaterThanOrEqual(piece.frame.minY, row.maxY)
            XCTAssertLessThan(piece.frame.maxY, walk.element(id: "ml-intake-new-piece").frame.minY)
            walk.shot("intake-to-piece")
            // The pieces to choose from, and back.
            try walk.press(piece, "the piece's field")
            let listed = walk.element(id: "ml-intake").buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Пьеса с записью")).firstMatch
            try walk.press(listed, "the piece among the pieces with notes")
            try walk.press(walk.button("Добавить к пьесе"), "the main button")
            try walk.until("the piece open on the recording added", timeout: 40) { $0.screen == "recording" && $0.ready }
            try walk.need(walk.button("К нотам"), "the recording is inside the piece with notes")
            XCTAssertFalse(walk.element(id: "ml-intake").exists, "the dialog is gone")
            walk.shot("intake-added")
            try walk.press(walk.button("К нотам"), "«К нотам»")
            try walk.until("the piece's notes", timeout: 20) { $0.screen == "score" && $0.ready }
        }
    }

    /// B-150: what happened, with the file's name, what will do, «Понятно»; nothing of the file becomes a piece.
    private func protected(_ orientation: UIDeviceOrientation) throws {
        try journey("protected", orientation, ["-ml-screens-reset", "-ml-screens-incoming", "protected"]) { walk in
            try walk.need(walk.element(id: "ml-intake-refused"), "the refusal", timeout: 20)
            try walk.need(walk.said("Эту запись открыть нельзя"), "its title")
            try walk.need(walk.said("«Autumn-live.m4p» защищена от копирования"), "what happened, with the file's name")
            try walk.need(walk.said("Подойдёт файл без защиты"), "what will do")
            walk.shot("intake-protected")
            try walk.press(walk.button("Понятно"), "«Понятно»")
            try walk.see("the refusal gone") { !walk.element(id: "ml-intake-refused").exists }
            try walk.need(walk.button(beginning: "Für Elise"), "the library still empty: its first-launch page")
            XCTAssertFalse(walk.button(beginning: "Autumn").exists, "no piece was made")
        }
    }

    /// B-152: the whole sound by default, a stretch marked from where the sound is, heard, and only it added.
    private func video(_ orientation: UIDeviceOrientation) throws {
        try journey("video", orientation, ["-ml-screens-reset", "-ml-screens-incoming", "video"]) { walk in
            try walk.need(walk.element(id: "ml-video-sound"), "«Звук из видео»", timeout: 20)
            let play = walk.element(id: "ml-video-play")
            try walk.see("the sound read", timeout: 30) { play.exists && play.isEnabled }
            let stretch = try walk.need(walk.element(id: "ml-video-stretch"), "the stretch in words")
            XCTAssertTrue(stretch.label.contains("0:00,0–0:50"), "the whole sound until a stretch is marked: \(stretch.label)")
            XCTAssertFalse(walk.element(id: "ml-video-all").isEnabled, "«Взять всё» has nothing to do yet")
            XCTAssertEqual(walk.element(id: "ml-intake-add").label, "Добавить весь звук")
            walk.shot("video-whole")

            let wave = try walk.need(walk.said("Звук видео целиком"), "the wave")
            wave.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)).tap()
            try walk.press(walk.element(id: "ml-video-start-here"), "«Начало здесь»")
            try walk.see("the stretch begins where the sound is") { !stretch.label.contains("0:00,0–") && stretch.label.contains("–0:50") }
            XCTAssertTrue(walk.element(id: "ml-video-all").isEnabled)
            XCTAssertEqual(walk.element(id: "ml-intake-add").label, "Добавить звук участка")
            try walk.press(play, "Play")
            try walk.need(walk.said("слушаете участок"), "the stretch is what plays")
            try walk.press(play, "Pause")
            walk.shot("video-stretch")

            try walk.press(walk.element(id: "ml-intake-add"), "«Добавить звук участка»")
            let added = try walk.until("the new piece open on the stretch's sound", timeout: 40) { $0.screen == "recording" && $0.ready }
            let length = added.int("length") ?? 0
            XCTAssertTrue((10_000...30_000).contains(length), "only the stretch was kept, of 50 s: \(length) ms")
        }
    }
}
