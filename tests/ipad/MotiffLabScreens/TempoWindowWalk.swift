import XCTest

/// The tempo of the notes' shelf and its window (canvas IN-22, IN-23), walked on a piece at its own tempo and left at it. `name`
/// begins its pictures' names.
@MainActor
struct TempoWindowWalk {
    let walk: Walk
    let name: String

    /// The shelf's tempo (kit rules, «Темп в ударах»): − goes to the metronome's mark before, and the number opens the window with
    /// the ready shares, the slider and the notes' ramp; at a tempo none of the shares is, none is chosen (Andrei's answer 3 of 18.12);
    /// a share sets the tempo and is chosen, and a touch outside closes the window.
    func ready() throws {
        XCTAssertEqual(try walk.need(walk.tempo(), "the shelf's tempo").value as? String, PieceTempo.own.spoken, "the piece's own tempo")
        try PieceControls(walk: walk).slower(to: 138)
        try walk.press(walk.tempo(), "the shelf's tempo")
        try walk.need(walk.element("Ускорять по кругу"), "the ramp's switch")
        walk.shot(name + "-tempo")
        for eighths in [36, 72, 108, 144, 180] {
            let ready = walk.button(PieceTempo(eighths: eighths).preset)
            XCTAssertTrue(ready.exists, "the ready share of \(eighths)")
            XCTAssertFalse(ready.isSelected, "138 is none of the ready shares, so none is chosen")
        }
        let own = walk.button(PieceTempo.own.preset)
        try walk.press(own, "the ready share 1.0")
        try walk.see("the ready share 1.0 chosen") { own.isSelected }
        walk.outside()
        try walk.see("the window closed") { !walk.element("Ускорять по кругу").exists }
        try walk.see("the piece's own tempo again") { walk.tempo().value as? String == PieceTempo.own.spoken }
    }

    /// A tempo of one's own in the window, by single beats (brief 4.4.5): «Медленнее на один удар» and back. Then the piece's own
    /// tempo corrected by a step there: it is said to be the musician's number, the share stays 1.0 and the tempo that sounds follows,
    /// until «вернуть 144» brings the notes' number back.
    func own() throws {
        func reads(_ tempo: PieceTempo, _ what: String) throws {
            try walk.see(what) { walk.tempo().value as? String == tempo.spoken }
        }
        try walk.press(walk.tempo(), "the shelf's tempo")
        try walk.press(walk.button("Медленнее на один удар"), "a beat slower")
        walk.outside()
        try reads(PieceTempo(eighths: 143), "a beat slower on the shelf")
        try walk.press(walk.tempo(), "the shelf's tempo")
        try walk.press(walk.button("Быстрее на один удар"), "a beat faster")

        let piece = try walk.need(walk.element("Темп пьесы"), "the piece's own tempo in the window")
        XCTAssertEqual(piece.value as? String, PieceTempo.own.number)
        try walk.need(walk.said("число из файла нот"), "where the number comes from")
        piece.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        try walk.need(walk.said("ваше число"), "the number the musician's")
        XCTAssertEqual(piece.value as? String, PieceTempo(eighths: 142).number)
        walk.shot(name + "-piece-tempo")
        walk.outside()
        try reads(PieceTempo(eighths: 142, of: 142), "the tempo that sounds after the piece's, the share as it was")
        try walk.press(walk.tempo(), "the shelf's tempo")
        try walk.press(walk.button("вернуть 144"), "«вернуть 144»")
        try walk.need(walk.said("число из файла нот"), "the notes' number again")
        XCTAssertFalse(walk.button("вернуть 144").exists, "nothing to bring back")
        walk.outside()
        try reads(.own, "the piece's own tempo again")
    }
}
