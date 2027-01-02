import XCTest

/// What the journeys do on the notes' screen by more than one word of its name: the shelf's hands and the arrows, the
/// phrases' numbers on the sheet, bars chosen by the finger, the speed, the count and the pencil.
@MainActor
struct PieceControls {
    let walk: Walk

    /// The hand `name` on the shelf: «left», «both», «right» (PolkaPieceHands).
    func hand(_ name: String) -> XCUIElement {
        walk.element(id: "ml-hand-" + name)
    }

    /// The number of the own phrase the page draws on the sheet: not the app's own element for VoiceOver, which may stand
    /// aside of it (#1227), nor the shelf's «Фраза 1, такты 1–4. Взять в работу».
    func number(ofPhrase number: Int) -> XCUIElement {
        walk.app.webViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Фраза \(number)")).firstMatch
    }

    /// How far to the right of the number the page draws the app's own element for VoiceOver stands (#1227): both out of
    /// one snapshot, once two looks say the same. In run 51501117254 one of the two was not in the tree for over 2 s, and
    /// which one was not known: a miss names it.
    func spokenAside(ofPhrase number: Int) throws -> CGFloat {
        var last: CGFloat?, missing = "both"
        for _ in 1...20 {
            let (drawn, spoken) = numbers(ofPhrase: number)
            if let drawn, let spoken {
                let aside = spoken.midX - drawn.midX
                if let last, abs(last - aside) < 1 { return aside }
                last = aside
                missing = "neither, but they do not stand still"
            } else {
                last = nil
                missing = drawn != nil ? "the app's own element" : spoken != nil ? "the page's number" : "both"
            }
            walk.pause(0.25)
        }
        let bars = walk.element(beginning: "такт ").exists ? "there" : "gone too"
        throw walk.miss("number \(number) of the page and the app's own element over it: missing is \(missing), VoiceOver's bars \(bars)")
    }

    /// Where one snapshot has the phrase's number the page draws and the app's own element over the notes.
    private func numbers(ofPhrase number: Int) -> (drawn: CGRect?, spoken: CGRect?) {
        guard let root = try? walk.app.snapshot() else { return (nil, nil) }
        var drawn: CGRect?, spoken: CGRect?
        var left: [(node: XCUIElementSnapshot, inPage: Bool)] = [(root, false)]
        while let (node, inPage) = left.popLast() {
            // The app's own ends at its bars, the shelf's goes on: «Фраза 1, такты 1–4. Взять в работу».
            if node.elementType == .button, node.label.hasPrefix("Фраза \(number),"), !node.label.contains(". ") {
                if inPage { drawn = node.frame } else { spoken = node.frame }
            }
            left.append(contentsOf: node.children.map { ($0, inPage || node.elementType == .webView) })
        }
        return (drawn, spoken)
    }

    /// Bars `first` to `last` chosen as Andrei's tests say: a finger held on the first and led to the last without lifting,
    /// from its first note to the other's last one.
    func choose(_ first: Int, _ last: Int, _ place: Range<Int>) throws {
        let to = try WorkedPiece.spot(of: last, at: 0.9, walk)
        try WorkedPiece.spot(of: first, at: 0.12, walk).press(forDuration: 1, thenDragTo: to)
        try walk.until("bars \(first)–\(last) the place") { $0.span("sel") == place }
    }

    /// A ready share of the tempo's window.
    func speed(_ tempo: PieceTempo) throws {
        try walk.press(walk.tempo(), "the shelf's tempo")
        try walk.press(walk.button(tempo.preset), "the ready share «\(tempo.preset)»")
        walk.outside()
        try reads(tempo)
    }

    /// The − of the shelf's tempo, once, to the metronome's mark before.
    func slower(to eighths: Int) throws {
        walk.tempo().coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        try reads(PieceTempo(eighths: eighths))
    }

    private func reads(_ tempo: PieceTempo) throws {
        try walk.see("«\(tempo.spoken)» on the shelf") { walk.tempo().value as? String == tempo.spoken }
    }

    /// What the shelf's arrows go by, chosen on the piece's map: «pages» or «phrases» (PolkaPieceLeafing).
    func leaf(by what: String) throws {
        let choice = try walk.need(walk.element(id: "ml-leaf-" + what), "«Стр. | Фразы» on the piece's map")
        if !choice.isSelected { try walk.press(choice, "the arrows by \(what)") }
        try walk.see("the arrows go by \(what)") { choice.isSelected }
    }

    /// The chosen phrase named by «Назвать» of the place's panel, which goes as the name is asked.
    func name(_ name: String) throws {
        try walk.press(walk.element(id: "ml-place"), "the place in the middle of the shelf")
        let naming = try walk.need(walk.element(id: "ml-place-panel").buttons["Назвать"], "«Назвать» in the place's panel")
        try walk.press(naming, "«Назвать» of the place's panel")
        let field = walk.app.textFields["Имя"]
        try walk.press(field, "the name's field")
        field.typeText(name)
        try walk.press(walk.button("Назвать"), "«Назвать»")
        try walk.need(walk.said("Названо: \(name)"), "the notice of the name")
    }

    /// The place's panel opened by a touch of the place, `body` in it, and closed by another.
    func placePanel(_ body: (XCUIElement) throws -> Void) throws {
        let panel = walk.element(id: "ml-place-panel")
        try walk.press(walk.element(id: "ml-place"), "the place in the middle of the shelf")
        try walk.need(panel, "the place's panel")
        try body(panel)
        try walk.press(walk.element(id: "ml-place"), "the place again")
        try walk.see("the place's panel closed") { !panel.exists }
    }

    /// The metronome's panel opened by «^» on the shelf, `body` in it, and closed by the same.
    func metronomePanel(_ body: (XCUIElement) throws -> Void) throws {
        let settings = walk.element(id: "ml-metronome-settings"), panel = walk.element(id: "ml-metronome-panel")
        try walk.press(settings, "«^» beside the metronome")
        try walk.need(panel, "the metronome's panel")
        try body(walk.element(id: "ml-panel"))
        try walk.press(settings, "«^» again")
        // Asked of the button: a window put away in half the screen stays in the tree (PolkaPanelWindowUITests).
        try walk.see("the metronome's panel closed") { !settings.isSelected }
    }

    /// The count before the music, the metronome's since it has no switch of its own (behavior.md, «Отсчёт и метроном»): «Только отсчёт»
    /// chosen, and the metronome turned on or off.
    func countIn(on: Bool, picture: String? = nil) throws {
        try metronomePanel { panel in
            let only = panel.buttons["Только отсчёт"], metronome = panel.switches["Метроном"]
            try walk.press(only, "«Только отсчёт»")
            try walk.see("«Только отсчёт» chosen") { only.isSelected }
            try walk.see("«Метроном» \(on ? "off" : "on") before the touch") { metronome.value as? String == (on ? "0" : "1") }
            try walk.press(metronome, "«Метроном»")
            try walk.see("«Метроном» \(on ? "on" : "off")") { metronome.value as? String == (on ? "1" : "0") }
            if let picture { walk.shot(picture) }
        }
    }

    /// «Повтор» touched with no place chooses nothing; then the dashed frame it points at, whose words begin with `offer`, takes the
    /// place (behaviour 4.4.3).
    func takePlaceOffered(_ offer: String, picture: String? = nil) throws {
        try walk.press(walk.button("Повтор места. Место не выбрано"), "«Повтор» with no place", timeout: 30)
        try walk.until("nothing chosen by itself") { $0.span("sel") == nil }
        let frame = try walk.need(walk.element(id: "ml-place-offer"), "the dashed frame")
        XCTAssertTrue(frame.label.hasPrefix(offer), frame.label)
        if let picture { walk.shot(picture) }
        try walk.press(frame, "the dashed frame")
    }

    /// The way back to the place left, on the shelf beside the arrow (canvas NE-06), one size whatever it says.
    func goBack() throws {
        let back = try walk.settled(walk.button(beginning: "Вернуться: "), "the way back").frame
        XCTAssertTrue(walk.element(id: "ml-shelf").frame.contains(back), "on the shelf")
        XCTAssertEqual(back.width, 88, accuracy: 1)
        try walk.press(walk.button(beginning: "Вернуться: "), "the way back")
    }

    /// Sight-reading's exit slider (kit «Игра с листа: выход сдвигом», D-01…D-03), touched by place from its handle at
    /// rest, as a finger would: a tap and a drag halfway spring back and the pages stay (E-sight-1); a drag past its end
    /// leaves.
    func leaveSightReading() throws {
        let exit = walk.button("Выйти из игры с листа")
        let slider = try walk.settled(exit, "the exit slider at the top").frame
        let origin = walk.app.coordinate(withNormalizedOffset: .zero)
        let handle = origin.withOffset(CGVector(dx: slider.minX + slider.height / 2, dy: slider.midY))
        handle.tap()
        walk.pause(1)
        XCTAssertTrue(exit.exists, "a tap on the slider does not leave")
        handle.press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: slider.midX, dy: slider.midY)))
        walk.pause(1)
        XCTAssertTrue(exit.exists, "a drag halfway springs back")
        handle.press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: slider.maxX + 20, dy: slider.midY)))
        try walk.see("sight-reading left after the slider was slid to its end", timeout: 6) { !exit.exists }
        try walk.need(walk.button("Библиотека"), "the screen back after it")
    }

    func takePencil() throws {
        try walk.press(walk.element(id: "ml-pencil"), "the pencil")
        try walk.need(walk.element(id: "ml-pencil-capsule"), "its tools over the map")
        // The pencil comes with its last drawing tool: a touch of the notes sets a boundary only with the phrases'.
        try walk.press(walk.element(id: "ml-pencil-phrase"), "the phrases' tool")
    }

    func putPencilAway() throws {
        try walk.press(walk.element(id: "ml-pencil-done"), "the pencil put away")
        try walk.see("the pencil's panel gone") { !walk.element(id: "ml-pencil-capsule").exists }
    }
}
