import XCTest

/// «Тактов в строке» in «Ещё» walked (brief 4.2.7, canvas NE-31; tests 3, 12 and 13 of 1.28): the list opens over «Ещё»,
/// fewer bars in a line make the notes larger in either orientation, a number at which they would run together says why and
/// is not taken, and «Плотные» changes no line. Which lines each choice gives: BarsInLineTests.
@MainActor
final class PolkaBarsInLineUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testFewerBarsInALineAreLargerNotes() throws {
        try WorkedPiece.untouched("bars-in-line", of: self) { walk in
            for (orientation, side) in [(UIDeviceOrientation.portrait, "port"), (.landscapeLeft, "land")] {
                XCUIDevice.shared.orientation = orientation
                try choose(walk, "5 тактов", picture: "bars-in-line-\(side)-list")
                let five = try walk.settled(walk.element("такт 2"), "the second bar, of five in a line").frame
                walk.shot("bars-in-line-\(side)-5")
                try choose(walk, "2 такта")
                try walk.see("the second bar larger, two in a line", timeout: 10) { walk.element("такт 2").frame.width > five.width * 1.5 }
                walk.shot("bars-in-line-\(side)-2")
            }
        }
    }

    func testANumberThatDoesNotFitIsNotTaken() throws {
        try WorkedPiece.untouched("bars-in-line-refused", of: self) { walk in
            let list = try openList(walk)
            let eight = try walk.need(walk.button("8 тактов"), "the row «8»", timeout: 10)
            XCTAssertFalse(eight.isEnabled, "eight bars of Für Elise run together")
            XCTAssertEqual(eight.value as? String, "ноты слипнутся")
            walk.shot("bars-in-line-refused")
            walk.outside()
            try walk.see("the list closed and «Ещё» still open") { !eight.exists && list.exists }
        }
    }

    /// Opens «Ещё» and in it the list, whose button is answered.
    private func openList(_ walk: Walk) throws -> XCUIElement {
        try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
        let list = walk.button("Тактов в строке")
        try walk.need(list, "«Тактов в строке»")
        XCTAssertLessThan(walk.button("Целиком").frame.minX, list.frame.minX, "the words of «Размер» have more room than the list (#1375)")
        try walk.press(list, "«Тактов в строке»")
        return list
    }

    private func choose(_ walk: Walk, _ row: String, picture: String? = nil) throws {
        let list = try openList(walk)
        try walk.see("«\(row)» can be chosen", timeout: 10) { walk.button(row).isEnabled }
        if let picture { walk.shot(picture) }
        try walk.press(walk.button(row), "«\(row)»")
        try walk.see("the list says «\(row)»") { list.value as? String == row }
        walk.outside()
        try walk.until("the notes drawn again", timeout: 30) { $0.screen == "score" && $0.ready }
    }
}
