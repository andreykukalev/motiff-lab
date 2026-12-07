import XCTest

/// The places built in versions 1.7 to 1.10, walked for the pictures (`picturesOnly`, v1.11 plan item 0, «снимки
/// "было"»): «Вид страницы» and concert mode, «Тональность» on the shelf and «Инструмент» (the guitar), a fingering
/// suggestion, a draft made from a selection and its view, a piece that is only its recording, and since v1.13 the loop's
/// tempo ramp. Each stops where what it photographs is not
/// there, and puts back what it changed as a player would, so the journey after it starts where it expects.
extension Walk {
    /// «Вид страницы» (v1.7 e-3), in «Вид» since v1.11: its menu, the pages as one strip («Лентой») and «По страницам»
    /// again; then concert mode (e-7): only the pages, left by the corner held, and turned off by the whole library's label
    /// (it stays on for the next piece until then), back to the notes.
    func pageViewAndConcert() throws {
        try openView()
        try need(button("Концертный режим"), "«Концертный режим» in the «Вид страницы» menu")
        shot("60-page-view")
        try press(option("Лентой", of: "Листание", at: 1), "«Лентой» in «Вид страницы»")
        try dismissPopover()
        shot("61-page-view-strip", settle: 1.5)
        try openView()
        try press(option("По страницам", of: "Листание", at: 0), "«По страницам» in «Вид страницы»")
        try press(button("Концертный режим"), "«Концертный режим» in «Вид страницы»")
        // No strips in concert mode (Strips `bare`): the bar's Back goes with them.
        try gone(button("Библиотека"), "the strips in concert mode")
        let cover = try need(element("Концертный режим"), "concert mode's pages")
        shot("62-concert", settle: 1.5)
        // Held --t-concert-hold, the corner's circle fills in --t-concert-exit (2.3 s in all), then concert mode is left.
        holdCorner(of: cover, for: 3.5)
        try gone(cover, "concert mode after its top right corner was held")
        try press(button("Библиотека"), "the library's panel, the strips back after concert mode")
        try press(button("Вся библиотека"), "the whole library")
        let label = button("Концертный режим")
        try need(label, "the whole library's «Концертный режим» label")
        shot("63-library-concert", settle: 1)
        try press(label, "the «Концертный режим» label, which turns it off")
        try gone(label, "the «Концертный режим» label")
        try press(button("К нотам"), "back to the notes")
        try until("the example piece's notes again", timeout: 60) { $0.screen == "score" && $0.ready }
    }

    /// «Тональность» on the shelf and «Инструмент» (v1.9 и-1, v1.10; the key the shelf's since v1.13): the key's popover;
    /// the notes two semitones up, the shelf's key saying the move; «Инструмент» with the instrument alone; the guitar
    /// version; then the piano's notes as written again.
    func instrumentKeyAndGuitar() throws {
        let up = button("На полтона выше")
        try openKey("on the piece's notes")
        shot("64-key")
        for step in 1...2 {
            try press(up, "a semitone up in «Тональность»")
            try until("the notes \(step) semitone(s) up") { $0.int("key") == step }
        }
        try dismissPopover()
        try until("the notes moved drawn", timeout: 30) { $0.int("key") == 2 && $0.ready }
        if shelfKey.exists, !shelfKey.label.contains("+2") { throw miss("no «+2» on the shelf's «Тональность»: «\(shelfKey.label)»") }
        shot("65-key-moved", settle: 2)

        try openKey("on the notes moved")
        try press(button("Как написано"), "«Как написано» in «Тональность»")
        try until("the notes as written") { $0.int("key") == 0 }
        try dismissPopover()
        let instrument = button(beginning: "Инструмент:")
        try press(instrument, "«Инструмент» in the bar")
        try need(button(id: "ml-instrument-guitar"), "«Гитара» in «Инструмент»")
        // v1.13: «Инструмент» is the instrument alone; the key is the shelf's.
        if up.exists { throw miss("«Тональность» still in «Инструмент»") }
        try pressRow(button(id: "ml-instrument-guitar"), "«Гитара» in «Инструмент»")
        try until("the guitar version shown", timeout: 45) { $0.on("guitar") && $0.ready }
        shot("66-instrument-guitar", settle: 1)
        try dismissPopover()
        shot("67-guitar", settle: 2)
        try press(instrument, "«Инструмент» on the guitar version")
        try pressRow(button(id: "ml-instrument-piano"), "«Фортепиано» in «Инструмент»")
        try until("the piano's notes again", timeout: 30) { !$0.on("guitar") && $0.ready }
        try dismissPopover()
    }

    /// Piano fingering on a selection (v1.10): «Аппликатура» among the selection's actions on the shelf (v1.11) opens its
    /// card at the selection, with the suggestion's digits in plum on the page; «Убрать» closes it and keeps nothing.
    func fingeringSuggestion() throws {
        try choosePhrase()
        try press(selectionAction("Аппликатура"), "«Аппликатура» among the selection's actions on the shelf")
        let keep = button("Оставить")
        try enabled(keep, "the fingering card's «Оставить», a suggestion worked out", timeout: 30)
        shot("68-fingering", settle: 2)
        try press(button("Убрать"), "«Убрать» on the fingering card")
        try gone(keep, "the fingering card")
        try clearSelection()
    }

    /// A draft (v1.1, ADR 0034) made from a selection: «Черновик» among the selection's actions on the shelf, the «В черновик» sheet and
    /// «Создать»; its view picked in the bar's switch, a view over the piece (no Sources in its More); back to the piece's
    /// notes by «Ноты». The probe then still reads the draft's view, whose controller has gone: this journey is the last
    /// on the example piece, and the next one launches the app again.
    func draftMadeAndOpened() throws {
        try choosePhrase()
        try press(selectionAction("Черновик"), "«Черновик» among the selection's actions on the shelf")
        let add = app.buttons.matching(NSPredicate(format: "label IN %@", ["Создать", "Добавить"])).firstMatch
        try enabled(add, "the «В черновик» sheet's «Создать», the sheet read", timeout: 20)
        shot("69-draft-sheet", settle: 1)
        try press(add, "«Создать» on the «В черновик» sheet")
        try gone(add, "the «В черновик» sheet")
        try clearSelection()
        let piece = probe()?.int("piece")
        try press(button("Черновик 1"), "the new draft in the bar's switch")
        try until("the draft's view drawn", timeout: 60) { $0.screen == "score" && $0.ready && $0.int("piece") != piece }
        shot("70-draft-view", settle: 2)
        if try sourcesInMore("on the draft's view") { throw miss("Sources in More on the draft's view, which a view over the piece has not") }
        // The probe goes on reading the draft's view: the switch shows the piece's own notes chosen once they are back.
        try choose(notesSwitch, "«Ноты» in the bar's switch", timeout: 30)
        shot("71-draft-back", settle: 2)
        guard try sourcesInMore("back on the piece's own notes") else { throw miss("no Sources in More back on the piece's own notes") }
    }

    /// «Постепенно ускорять» (v1.13): Цикл held on a selection opens its menu, the ramp turned on there takes the pace to
    /// its start and Цикл shows it («такты … · 70 %»); held again, it is turned off. The pace stays where the ramp left it
    /// (E-ramp-2), so this journey comes after those that play on the example piece.
    func tempoRamp() throws {
        try choosePhrase()
        let cycle = button(beginning: "Цикл ·")
        try settled(cycle, "Цикл on the shelf with a selection")
        cycle.press(forDuration: 1.2)
        let ramp = button(beginning: "Постепенно ускорять")
        try need(ramp, "«Постепенно ускорять» in Цикл's menu, Цикл held")
        shot("79-loop-menu", settle: 1)
        try pressRow(ramp, "«Постепенно ускорять» in Цикл's menu")
        try need(button(beginning: "Цикл ·"), "Цикл after the ramp turned on")
        let on = button(beginning: "Цикл ·").label
        if !on.contains("постепенно ускоряется") { throw miss("Цикл does not say the ramp is on: «\(on)»") }
        shot("80-ramp-on", settle: 1)
        button(beginning: "Цикл ·").press(forDuration: 1.2)
        try pressRow(button(beginning: "Постепенно ускорять"), "«Постепенно ускорять» again, to turn it off")
        try clearSelection()
    }

    /// A piece that is only its recording (v1.1, finding 29): its waveform between the strips with the small player, and
    /// Sources from the bar's More with the recording's row. Nothing is recognised: the sheet is closed again.
    func recordingScreen() throws {
        shot("72-recording", settle: 2)
        try openSources("on the recording")
        shot("73-recording-sources", settle: 1)
        try press(button("Закрыть другие версии"), "Close Sources")
    }

    /// The control is there and enabled within `timeout` (a sheet's or a card's action once what it acts on is read).
    private func enabled(_ element: XCUIElement, _ what: String, timeout: TimeInterval) throws {
        try need(element, what, timeout: timeout)
        let start = Date()
        while !element.isEnabled {
            guard Date().timeIntervalSince(start) < timeout else { throw miss("\(what): not enabled after \(Int(timeout)) s") }
            pause(0.5)
        }
    }
}
