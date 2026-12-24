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

    /// How far to the right of the number the page draws the app's own element for VoiceOver stands (#1227), the furthest
    /// of those over the notes, of which the page's own is one. All of them from one snapshot: the page is laid out again
    /// meanwhile, and an element asked for by its number in the list may be gone (run 51501117254).
    func spokenAside(ofPhrase number: Int) throws -> CGFloat {
        let notes = walk.element(id: "ml-notes").frame
        let drawn = try walk.settled(self.number(ofPhrase: number), "number \(number) over the notes").frame
        var aside: [CGFloat] = []
        var left: [XCUIElementSnapshot] = [try walk.app.snapshot()]
        while let next = left.popLast() {
            if next.elementType == .button, next.label.hasPrefix("Фраза \(number)"), notes.intersects(next.frame) {
                aside.append(next.frame.midX - drawn.midX)
            }
            left.append(contentsOf: next.children)
        }
        guard aside.count > 1, let furthest = aside.max(by: { abs($0) < abs($1) }) else {
            throw walk.miss("the app's own element for number \(number) beside the page's")
        }
        return furthest
    }

    /// Bars `first` to `last` chosen as Andrei's tests say: a finger held on the first and led to the last without lifting,
    /// from its first note to the other's last one.
    func choose(_ first: Int, _ last: Int, _ place: Range<Int>) throws {
        let to = try WorkedPiece.spot(of: last, at: 0.9, walk)
        try WorkedPiece.spot(of: first, at: 0.12, walk).press(forDuration: 1, thenDragTo: to)
        try walk.until("bars \(first)–\(last) the place") { $0.span("sel") == place }
    }

    /// A preset of the speed's popover.
    func speed(_ percent: Int) throws {
        try walk.press(walk.tempo(), "the tempo's «Скорость»")
        try walk.press(walk.button("\(percent) %"), "the preset «\(percent) %»")
        walk.outside()
        try walk.see("«\(percent) %» on the shelf") { walk.tempo().value as? String == "\(percent) %" }
    }

    /// The − of the shelf's speed, once.
    func slower(to percent: Int) throws {
        walk.tempo().coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        try walk.see("«\(percent) %» between − and +") { walk.tempo().value as? String == "\(percent) %" }
    }

    /// The chosen phrase named by «Назвать» of the place's panel, which goes as the name is asked.
    func name(_ name: String) throws {
        try walk.press(walk.element(id: "ml-place"), "the place in the middle of the shelf")
        try walk.press(walk.element(id: "ml-place-panel").buttons["Назвать"], "«Назвать» of the place's panel")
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

    func countIn(on: Bool) throws {
        try placePanel { panel in
            let count = panel.switches["Отсчёт"]
            try walk.see("«Отсчёт» \(on ? "off" : "on") before the touch") { count.value as? String == (on ? "0" : "1") }
            try walk.press(count, "«Отсчёт»")
            try walk.see("«Отсчёт» \(on ? "on" : "off")") { count.value as? String == (on ? "1" : "0") }
        }
    }

    func takePencil() throws {
        try walk.press(walk.element(id: "ml-pencil"), "the pencil")
        try walk.need(walk.element(id: "ml-pencil-capsule"), "its panel in the title's place")
    }

    func putPencilAway() throws {
        try walk.press(walk.element(id: "ml-pencil-done"), "«Готово»")
        try walk.see("the pencil's panel gone") { !walk.element(id: "ml-pencil-capsule").exists }
    }
}
