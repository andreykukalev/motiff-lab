import XCTest

/// «Размер нот» in «Ещё» walked (brief 4.2.7; #1332): each step in either orientation, with its picture. How much larger
/// each step shows the notes, in every view, is counted in LargerNotesTests.
@MainActor
final class PolkaNotesSizeUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTheNotesGrowWithTheirSize() throws {
        try WorkedPiece.untouched("notes-size", of: self) { walk in
            for (orientation, side) in [(UIDeviceOrientation.portrait, "port"), (.landscapeLeft, "land")] {
                XCUIDevice.shared.orientation = orientation
                let first = try walk.settled(walk.element("такт 1"), "the first bar at 100 %").frame
                walk.shot("notes-size-\(side)-100")
                try step(walk, by: 1, times: 1, to: "110 %")
                try walk.see("the first bar larger at 110 %", timeout: 10) { walk.element("такт 1").frame.height > first.height * 1.03 }
                walk.shot("notes-size-\(side)-110")
                try step(walk, by: 1, times: 4, to: "150 %")
                try walk.see("the first bar larger", timeout: 10) { walk.element("такт 1").frame.height > first.height * 1.2 }
                walk.shot("notes-size-\(side)-150")
                try step(walk, by: -1, times: 5, to: "100 %")
                try walk.see("the first bar as it was", timeout: 10) { abs(walk.element("такт 1").frame.height - first.height) < 2 }
                try step(walk, by: -1, times: 2, to: "80 %")
                // Its width: the bar's height is over both staves, which Verovio may spread on the page.
                try walk.see("the first bar narrower at 80 %", timeout: 10) { walk.element("такт 1").frame.width < first.width * 0.9 }
                walk.shot("notes-size-\(side)-80")
                try step(walk, by: 1, times: 2, to: "100 %")
            }
        }
    }

    /// Presses − (-1) or + (1) of «Размер нот» in «Ещё» until it says `percent`, and closes the menu.
    private func step(_ walk: Walk, by change: Int, times: Int, to percent: String) throws {
        try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
        let size = try walk.need(walk.element("Размер нот"), "«Размер нот» in «Ещё»")
        for _ in 0..<times { size.coordinate(withNormalizedOffset: CGVector(dx: change > 0 ? 0.9 : 0.1, dy: 0.5)).tap() }
        try walk.see("«Размер нот» says \(percent)") { (size.value as? String).map { said in said.filter(\.isNumber) == percent.filter(\.isNumber) } ?? false }
        walk.outside()
        try walk.until("the notes drawn again", timeout: 30) { $0.screen == "score" && $0.ready }
    }
}
