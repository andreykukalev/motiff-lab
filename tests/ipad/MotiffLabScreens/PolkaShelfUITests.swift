import UIKit
import XCTest

/// The notes' shelf in landscape (kit rules, «Семь правок», 23.12, «Полка»; canvas PS-01, PS-02), on Für Elise opened
/// from a library cleared by the walk: Play stands in the middle of the shelf, at the same point with no place, with one
/// and after its cross; the hand is there with no place too, and each touch goes on, both, left, right, both. Where the
/// groups stand at every width is `PolkaShelfTests`'.
@MainActor
final class PolkaShelfUITests: XCTestCase {
    func testPlayStandsStillInTheMiddleAndTheHandIsAlwaysThere() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-shelf", dark: false, test: self)
        walk.launch(["-ml-screens-reset"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
        let clean = try walk.settled(walk.button("Слушать пьесу"), "Play with no place", timeout: 30).frame
        XCTAssertEqual(clean.midX, walk.app.frame.midX, accuracy: 1, "Play in the middle of the shelf")
        try hand(walk)

        walk.app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).doubleTap()
        let placed = try walk.settled(walk.button("Слушать место"), "Play of the place chosen", timeout: 6).frame
        XCTAssertEqual(placed.midX, clean.midX, accuracy: 1, "Play does not move as a place is chosen")
        try hand(walk)
        walk.shot("polka-shelf-place")
        try walk.press(walk.button("Снять место"), "the place's cross")
        let cleared = try walk.settled(walk.button("Слушать пьесу"), "Play with no place again", timeout: 6).frame
        XCTAssertEqual(cleared.midX, clean.midX, accuracy: 1)
    }

    private func hand(_ walk: Walk) throws {
        let hand = try walk.need(walk.element(id: "ml-hand"), "the hand on the shelf")
        try walk.see("the hand ready with the sound", timeout: 30) { hand.isEnabled }
        for next in ["Левая", "Правая", "Обе"] {
            try walk.press(hand, "the hand")
            try walk.see("the hand «\(next)»") { hand.label == "Руки: \(next). Сменить" }
        }
    }
}
