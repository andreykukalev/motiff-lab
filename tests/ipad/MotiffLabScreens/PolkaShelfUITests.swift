import UIKit
import XCTest

/// The notes' shelf in landscape (kit rules, «Полка „Место в центре“», 23.12; canvas PS-01, PS-02), on Für Elise opened
/// from a library cleared by the walk: the place stands in the middle of the shelf, dashed with the line at the cursor
/// while none is chosen, taken by a touch, and dashed again after its cross; it and the sound's button stay where they
/// are; the three hands are there with no place too, one touch each; the metronome goes on and off by its one touch, and «^» beside it opens its settings.
/// Where the groups stand at every width is `PolkaShelfLayoutTests`'.
@MainActor
final class PolkaShelfUITests: XCTestCase {
    func testThePlaceStandsStillInTheMiddleAndTheHandsAreAlwaysThere() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-shelf", dark: false, test: self)
        walk.launch(["-ml-screens-reset"])
        defer { walk.app.terminate() }
        try walk.openFurElise()
        try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
        let sound = try walk.settled(walk.button("Слушать пьесу"), "the sound's button with no place", timeout: 30).frame
        let offer = walk.element(id: "ml-place-offer")
        let offered = try walk.settled(offer, "the line at the cursor, to take", timeout: 30)
        XCTAssertTrue(offered.label.hasPrefix("Строка"), offered.label)
        XCTAssertEqual(offered.frame.midX, walk.app.frame.midX, accuracy: 1, "in the middle of the shelf")
        try hands(walk)
        try metronome(walk)
        walk.shot("polka-shelf-offer")

        let middle = offered.frame
        try walk.press(offer, "the line at the cursor")
        try walk.until("a place, silent") { $0.span("sel") != nil && !$0.on("playing") }
        XCTAssertEqual(try walk.settled(walk.button("Слушать место"), "the sound's button of the place", timeout: 6).frame, sound)
        XCTAssertEqual(try walk.settled(walk.button("Снять место"), "the place's cross").frame.maxX, middle.maxX, accuracy: 3)
        try hands(walk)
        walk.shot("polka-shelf-place")
        try walk.press(walk.button("Снять место"), "the place's cross")
        XCTAssertEqual(try walk.settled(offer, "the line to take again", timeout: 6).frame, middle)
    }

    /// Test 2 of build 1.30 (IN-01): a touch a little beside a button is that button's; a finger that slides to its edge
    /// still presses it and one led away does nothing; the piece's map takes a touch a little over it.
    func testATouchBesideAButtonIsTheButtons() throws {
        try WorkedPiece.untouched("near-touch", of: self) { walk in
            let paper = SheetPaper(walk: walk)
            let sound = try walk.settled(walk.button("Слушать пьесу"), "Play").frame
            let over = paper.point(sound.midX, sound.minY - 8)
            over.tap()
            try walk.until("8 points over Play it plays") { $0.on("playing") }
            over.tap()
            try walk.until("and pauses") { !$0.on("playing") }

            let play = paper.point(sound.midX, sound.midY)
            play.press(forDuration: 0.1, thenDragTo: paper.point(sound.midX, sound.minY - 30))
            try walk.until("the finger 30 points from Play's edge still presses it") { $0.on("playing") }
            play.press(forDuration: 0.1, thenDragTo: paper.point(sound.midX, sound.minY - 60))
            walk.pause(1)
            try walk.until("60 points away it presses nothing") { $0.on("playing") }
            try walk.press(walk.button("Пауза"), "Pause")

            let map = walk.map.frame, shown = walk.map.value as? String
            // Its element is what takes a touch: 12 over the 32 drawn.
            paper.point(map.maxX - map.width / 10, map.minY + 4).tap()
            try walk.see("the notes led on by a touch 8 points over the map drawn") { walk.map.value as? String != shown }
            XCTAssertEqual(walk.map.frame, map, "the map at rest as it was")
        }
    }

    private func hands(_ walk: Walk) throws {
        try walk.see("the hands ready with the sound", timeout: 30) { PieceControls(walk: walk).hand("both").isEnabled }
        XCTAssertTrue(PieceControls(walk: walk).hand("both").isSelected)
        for name in ["left", "right", "both"] {
            try walk.press(PieceControls(walk: walk).hand(name), "the hand «\(name)»")
            try walk.see("«\(name)» alone chosen") {
                ["left", "both", "right"].allSatisfy { PieceControls(walk: walk).hand($0).isSelected == ($0 == name) }
            }
        }
    }

    private func metronome(_ walk: Walk) throws {
        let metronome = walk.element(id: "ml-metronome")
        for on in [true, false] {
            try walk.press(metronome, "the metronome")
            try walk.see("the metronome \(on ? "on" : "off")") { metronome.isSelected == on }
            XCTAssertFalse(walk.element(id: "ml-metronome-panel").exists, "no panel opens")
        }
        let settings = walk.element(id: "ml-metronome-settings"), panel = walk.element(id: "ml-metronome-panel")
        try walk.press(settings, "«^» beside the metronome")
        try walk.need(panel, "the metronome's settings")
        try walk.press(settings, "«^» again")
        try walk.see("the settings closed") { !panel.exists }
        XCTAssertFalse(metronome.isSelected, "the settings turn nothing on")
    }
}
