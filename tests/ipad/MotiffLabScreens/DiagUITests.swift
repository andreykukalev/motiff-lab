import UIKit
import XCTest

/// Throwaway: the red line led and Escape pressed again and again, with what reached the app and the page.
@MainActor
final class DiagUITests: XCTestCase {
    private func say(_ what: String, _ probe: Probe?) {
        print("SCREEN-DIAG \(what) · tick=\(probe?["tick"] ?? "?") across=\(probe?["across"] ?? "?") panels=\(probe?["panels"] ?? "?") first=\(probe?["first"] ?? "?") over=\(probe?["over"] ?? "?")")
        print("SCREEN-DIAG-NATIVE \(probe?["native"] ?? "?")")
        print("SCREEN-DIAG-PAGE \(probe?["page"] ?? "?")")
    }

    func testALineLed() throws {
        try WorkedPiece.journey("diag-line", .light, of: self) { piece in
            let walk = piece.walk, paper = SheetPaper(walk: walk)
            var kept = 0, lost = 0
            for round in 1...4 {
                let away = round % 2 == 1
                try PieceControls(walk: walk).choose(6, 7, 3840..<5280)
                if away { try paper.hide() }
                try WorkedPiece.spot(of: 7, at: 1, walk).press(forDuration: 0.1, thenDragTo: WorkedPiece.spot(of: 8, at: 0.98, walk))
                try walk.until("the edge a bar further") { $0.span("sel") == 3840..<5760 }
                let start = try WorkedPiece.spot(of: 10, at: 0.3, walk), from = try WorkedPiece.spot(of: 10, at: 0.2, walk)
                let to = try WorkedPiece.spot(of: 10, at: 0.85, walk)
                for turn in 1...9 {
                    start.tap()
                    try walk.until("the red line in bar 10") { $0.int("tick") == 6480 }
                    walk.pause(turn % 3 == 0 ? 2 : 0.3)
                    from.press(forDuration: 0.1, thenDragTo: to)
                    walk.pause(0.6)
                    let probe = walk.probe()
                    let moved = (probe?.int("tick") ?? 0) > 6480
                    if moved { kept += 1 } else { lost += 1 }
                    say("LINE round \(round) away \(away) turn \(turn) \(moved ? "moved" : "LOST")", probe)
                }
                if away { try paper.show() }
                try walk.press(walk.button("Снять место"), "«Снять место»")
            }
            print("SCREEN-DIAG LINE TOTAL moved \(kept) lost \(lost)")
        }
    }

    func testBKeys() throws {
        try WorkedPiece.untouched("diag-keys", of: self) { walk in
            let paper = SheetPaper(walk: walk)
            @MainActor func key(_ key: XCUIKeyboardKey, _ name: String, _ modifiers: XCUIElement.KeyModifierFlags = []) {
                walk.app.typeKey(key.rawValue, modifierFlags: modifiers)
                walk.pause(1.2)
                say("KEY \(name)", walk.probe())
            }
            say("KEY none yet", walk.probe())
            key(.rightArrow, "right before anything")
            key(.leftArrow, "left before anything")
            for turn in 1...6 {
                if turn % 2 == 1 {
                    try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
                    try walk.press(walk.button("Спрятать панели"), "«Спрятать панели»")
                    try paper.gone("«Спрятать панели»")
                } else {
                    try paper.hide()
                }
                let how = turn % 2 == 1 ? "menu" : "paper"
                if turn > 2 {
                    key(.rightArrow, "right away by \(how)")
                    key(.leftArrow, "left away by \(how)")
                }
                key(.escape, "ESCAPE away by \(how)")
                if walk.probe()?["panels"] == "0" {
                    walk.app.typeKey(".", modifierFlags: .command)
                    walk.pause(1.2)
                    say("KEY Cmd+. away by \(how)", walk.probe())
                }
                if walk.probe()?["panels"] == "0" { try paper.show() }
            }
        }
    }

    func testCTheRunEndsHere() {
        XCTFail("The run is a diagnosis: it fails so that its log is kept and no build for the iPad follows")
    }
}
