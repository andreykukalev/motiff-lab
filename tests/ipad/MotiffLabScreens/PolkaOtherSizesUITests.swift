import UIKit
import XCTest

/// The notes' screen where Andrei's tests of 1.26 do not go (test 10 and its note: «Тёмную тему, английский язык, крупный
/// текст и другие размеры iPad агенты проверяют до вас»): its pictures on a mini and a 10.2-inch iPad, in a third of the
/// screen, with the largest text and in English, each with the shelf, the place taken, its panel, the tools, the pencil
/// and the notes alone; and a raised panel as the iPad turns. Only with the pictures asked for: the runner has one iPad, so
/// the app is laid out in a part of its window (`-ml-screens-window`). Everything is found by its id: English has other
/// names. Where the shelf's groups stand at every width is PolkaShelfLayoutTests'.
@MainActor
final class PolkaOtherSizesUITests: XCTestCase {
    private static let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    func testAMini() throws { try pictures("mini", .light, WindowPart.arguments(1133, 744)) }
    func testAMiniInPortrait() throws { try pictures("mini", .lightPortrait, WindowPart.arguments(744, 1133)) }
    func testA10InchIPad() throws { try pictures("10-2", .light, WindowPart.arguments(1080, 810)) }
    func testA10InchIPadInPortrait() throws { try pictures("10-2", .lightPortrait, WindowPart.arguments(810, 1080)) }
    func testAThirdOfTheScreen() throws { try pictures("third", .light, WindowPart.arguments(375, 820), fromBelow: true) }
    func testTheLargestText() throws { try pictures("largest-text", .light, Self.largest) }
    func testTheLargestTextInPortrait() throws { try pictures("largest-text", .lightPortrait, Self.largest) }
    func testTheLargestTextInHalfTheScreen() throws { try pictures("largest-text", .half, Self.largest) }
    func testEnglish() throws { try pictures("english", .light, ["-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]) }

    /// `fromBelow`: the panels open from the bottom, and the place's first system must stand whole above each.
    private func pictures(_ name: String, _ look: ScreensLook, _ arguments: [String], fromBelow: Bool = false) throws {
        try Walk.picturesAsked()
        try WorkedPiece.launched(name, look, of: self, ["-ml-screens-worked"] + arguments) { walk in
            try walk.openNotes("К Элизе")
            let offer = walk.element(id: "ml-place-offer"), paper = SheetPaper(walk: walk)
            try walk.need(offer, "the phrase offered", timeout: 30)
            walk.shot("size-\(name)-1-offered")
            try walk.press(offer, "the phrase in the middle")
            try walk.until("the theme the place") { $0.span("sel") == WorkedPiece.theme }
            walk.shot("size-\(name)-2-taken")
            for (step, button, panel) in [(3, "ml-place", "ml-place-panel"), (4, "ml-tools", "ml-tools-panel")] {
                try walk.press(walk.element(id: button), "«\(button)»")
                try walk.need(walk.element(id: panel), "«\(panel)»")
                walk.shot("size-\(name)-\(step)-\(panel)")
                if fromBelow { try WorkedPiece.whole(bar: 1, above: walk.element(id: panel), walk) }
                try walk.press(walk.element(id: button), "«\(button)» again")
                try walk.see("«\(panel)» closed") { !walk.element(id: panel).exists }
            }
            let controls = PieceControls(walk: walk)
            try controls.takePencil()
            walk.shot("size-\(name)-5-pencil")
            try controls.putPencilAway()
            try paper.hide()
            walk.shot("size-\(name)-6-notes-alone")
            try paper.show()
        }
    }

    /// «Инструменты» raised in portrait stay open as the iPad turns to landscape and back, the place as it was.
    func testARaisedPanelAsTheIPadTurns() throws {
        try WorkedPiece.journey("turned", .lightPortrait, of: self) { piece in
            let walk = piece.walk
            try piece.next(WorkedPiece.second)
            try piece.tools()
            walk.shot("turned-1-raised")
            for (orientation, name) in [(UIDeviceOrientation.landscapeLeft, "turned-2-landscape"), (.portrait, "turned-3-back")] {
                XCUIDevice.shared.orientation = orientation
                try walk.see("the iPad turned") {
                    let window = walk.app.windows.firstMatch.frame
                    return (window.width > window.height) == (orientation == .landscapeLeft)
                }
                try walk.settled(walk.element(id: "ml-tools-panel"), "«Инструменты» still open")
                try walk.until("the place as it was") { $0.span("sel") == WorkedPiece.second }
                walk.shot(name)
            }
        }
    }
}
