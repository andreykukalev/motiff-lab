import UIKit
import XCTest

/// The bookmarks of a recording on its screen of the kit «Полка» (Workspace/PolkaRecording; canvas ZV-29, ZV-32…ZV-34),
/// launched on a library that holds one piece that is only a recording (`-ml-screens-recording`): a finger led sideways along
/// the wave draws a segment; the flag of the bar keeps it, and its name is typed over the wave; the bookmark's name over the
/// wave chooses it again and starts no sound; «Закладки» lists it, its «•••» renames it and deletes it, and «Вернуть» brings
/// it back; and it is there when the piece opens again. Each asserts by the probe (`… sel= playing= kept=<segments>/<marks>`)
/// and the screen's names. Landscape and portrait always; the pictures when they are asked for (SCREENS_DIR).
@MainActor
final class PolkaRecordingSegmentsUITests: XCTestCase {
    func testLandscape() throws { try keep(.landscapeLeft) }

    func testPortrait() throws { try keep(.portrait) }

    private func keep(_ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-segments-" + (orientation.isLandscape ? "land" : "port"), dark: false, test: self)
        walk.launch(["-ml-screens-reset", "-ml-screens-recording"])
        defer { walk.app.terminate() }
        do {
            try walk.openRecording()
            try walk.until("the wave drawn", timeout: 30) { $0.on("wave") && $0["kept"] == "0/0" }
            let drawn = try walk.drawSegment()
            walk.shot("segments-drawn")
            try save(walk, drawn)
            try choose(walk, drawn)
            try renameAndRemove(walk)
            try reopen(walk)
        } catch {
            walk.failed("segments")
            throw error
        }
    }

    /// The flag keeps the segment at once; its name is typed after.
    private func save(_ walk: Walk, _ drawn: Range<Int>) throws {
        try walk.press(walk.element(id: "ml-region-flag"), "the flag of the bar")
        let kept = try walk.until("the segment kept") { $0["kept"] == "1/0" }
        XCTAssertEqual(kept.span("sel"), drawn, "the bookmark is the segment")
        try name(walk, "тема")
        walk.shot("segments-kept")
    }

    /// Types `words` in the bookmark's field over the wave, which has the keyboard, and ends it.
    private func name(_ walk: Walk, _ words: String) throws {
        let field = walk.app.textFields["ml-recording-name"]
        try walk.need(field, "the bookmark's name at its place")
        field.typeText(words + "\n")
        try walk.see("the name typed") { !field.exists && self.bookmark(walk, words).exists }
    }

    /// The bookmark's name over the wave.
    private func bookmark(_ walk: Walk, _ words: String) -> XCUIElement {
        walk.app.buttons.matching(NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "ml-recording-bookmark", words)).firstMatch
    }

    private func choose(_ walk: Walk, _ drawn: Range<Int>) throws {
        try walk.press(walk.element(id: "ml-region-clear"), "«Снять участок»")
        try walk.until("no segment, the bookmark kept") { $0["sel"] == "none" && $0["kept"] == "1/0" }
        try walk.press(bookmark(walk, "тема"), "the bookmark's name over the wave")
        try walk.until("the bookmark is the segment, and no sound starts") { $0.span("sel") == drawn && !$0.on("playing") }
    }

    /// «Закладки» in the top bar, or in «•••» where the bar has no room for it; its row's «•••».
    private func renameAndRemove(_ walk: Walk) throws {
        try list(walk)
        try walk.need(walk.element(id: "ml-bookmarks-row"), "the bookmark's row")
        walk.shot("segments-panel")
        let more = walk.button(beginning: "Переименовать, удалить")
        try walk.press(more, "the row's «•••»")
        try walk.press(walk.button("Переименовать"), "«Переименовать»")
        try name(walk, " первая")
        if !more.exists { try list(walk) }
        try walk.press(more, "the row's «•••» again")
        try walk.press(walk.button("Удалить"), "«Удалить»")
        // The notice's «Вернуть» at once, the probe after: it stays 4 s.
        try walk.need(walk.said("Закладка удалена"), "the notice of the removal")
        try walk.press(walk.button("Вернуть"), "«Вернуть»")
        try walk.until("the bookmark back") { $0["kept"] == "1/0" }
    }

    private func list(_ walk: Walk) throws {
        let button = walk.element(id: "ml-bookmarks")
        if button.exists { return try walk.press(button, "«Закладки»") }
        try walk.press(walk.button(beginning: "Ещё"), "«•••»")
        try walk.press(walk.button("Закладки"), "«Закладки» in «•••»")
    }

    private func reopen(_ walk: Walk) throws {
        try walk.press(walk.button("Библиотека"), "«Библиотека»")
        try walk.see("the library back", timeout: 10) { !walk.element(id: "ml-wave").exists }
        try walk.openRecording()
        try walk.until("the bookmark kept with the piece") { $0["kept"] == "1/0" }
        try walk.need(bookmark(walk, "первая"), "its name over the wave")
    }
}
