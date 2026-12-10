import XCTest

/// The piece map (v1.19 «Схема гармонии», plan item 6), on the example: it opens on the harmony scheme of a section, whose
/// letters, chords and arrows choose what its card shows, and plays the section with the map's one «Играть вместе» beside.
extension Walk {
    /// MAP-01 and MAP-02: Für Elise's map opened from the piece's door with nothing selected; section B then section A
    /// chosen on the form strip; the chord C on A's scheme shows its own card, without «Сыграть самому»; the arrow Am → E
    /// shows its move «Уйти и вернуться» again, with «Сыграть самому»; «Сыграть раздел», the one «Играть вместе» beside it,
    /// reads «Стоп» while the section sounds and stops it; the map's Back returns to the notes. The scheme is drawn on a
    /// canvas: its chords and arrows are VoiceOver's elements over it, and a finger's touch at one is what the scheme's own
    /// hit test takes (E-scheme-3), so they are touched where they stand rather than pressed as buttons.
    func harmonyScheme() throws {
        try until("the sound loaded", timeout: 30) { $0.on("sound") }
        let door = button(id: "ml-door-map")
        if door.exists {
            try press(door, "the piece's door «Карта пьесы»")
        } else {
            try pressRow(selectionAction("Карта пьесы"), "«Карта пьесы» in the piece's «Ещё…» (E-shelf-2)")
        }
        try need(button("Раздел B"), "the map's form strip, its scheme first", timeout: 20)
        try choose(button("Раздел B"), "section B on the form strip")
        try choose(button("Раздел A"), "section A on the form strip, its first")

        let yourself = button("Сыграть самому")
        try need(yourself, "the card of section A's first move, with «Сыграть самому»")
        let chord = try need(button(beginning: "C, "), "the chord C on section A's scheme")
        try touch(chord, "the chord C")
        try gone(yourself, "the move's card once the chord C is chosen")
        let arrow = try need(button(beginning: "ля минор → ми мажор"), "the arrow Am → E on section A's scheme")
        try touch(arrow, "the arrow Am → E")
        try need(yourself, "the move's card again after the arrow Am → E")
        try need(said("Уйти и вернуться"), "the move's name on its card")
        shot("81-map-scheme", settle: 1)

        let play = button(id: "ml-scheme-play")
        try need(play, "«Сыграть раздел» under the scheme")
        let together = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Играть вместе'"))
        guard together.count == 1 else { throw miss("\(together.count) «Играть вместе» on the map where one stands, beside «Сыграть раздел»") }
        let map = app.scrollViews.containing(.button, identifier: "ml-scheme-play").firstMatch
        for _ in 0..<4 where !play.isHittable { map.swipeUp(); pause(0.5) }
        guard play.label == "Сыграть раздел" else { throw miss("«\(play.label)» where «Сыграть раздел» stands") }
        try press(play, "«Сыграть раздел»")
        try reads(play, "Стоп", "«Сыграть раздел» while the section sounds")
        try press(play, "«Стоп» on the section sounding")
        try reads(play, "Сыграть раздел", "«Сыграть раздел» once the section is stopped")

        try press(button("Вернуться к нотам"), "the map's Back")
        try until("the notes again after the map's Back", timeout: 10) { $0.screen == "score" && $0.ready && !$0.playing }
    }

    /// A finger's touch at the middle of `element`, where it stands, whether XCTest calls it hittable or not; a miss
    /// where its middle is off the screen, so the touch never lands on something else.
    private func touch(_ element: XCUIElement, _ what: String) throws {
        let frame = element.frame
        guard app.windows.firstMatch.frame.contains(CGPoint(x: frame.midX, y: frame.midY)) else {
            throw miss("\(what) is off the screen")
        }
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        pause(0.5)
    }

    /// The control's label reads `words` within a few seconds, or the journey stops here.
    private func reads(_ element: XCUIElement, _ words: String, _ what: String) throws {
        let start = Date()
        while element.label != words {
            guard Date().timeIntervalSince(start) < 10 else { throw miss("\(what): «\(element.label)» where «\(words)» stands") }
            pause(0.25)
        }
    }
}
