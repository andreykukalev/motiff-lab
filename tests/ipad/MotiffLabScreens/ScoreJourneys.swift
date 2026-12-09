import XCTest

/// The journeys on the example piece's score (architecture blueprint 6.1, layer T4): each asserts what a player does and
/// sees, through the controls and the app's probe, and names the entries of the UX baseline (`docs/ux-baseline.md`) it
/// protects. Each starts and ends on the score with nothing over the page, no selection and nothing playing.
extension Walk {
    /// The example piece opened from the empty library and played: the sound loads and the playing moves on.
    func openExampleAndPlay() throws {
        try openExample()
        try need(button("Библиотека"), "Back in the score's bar")
        try need(button("Инсайты"), "Insights in the score's bar")
        try need(more, "More in the score's bar")
        // Since v1.11 (plan item 1) the three modes are the mode button's menu, «Вид страницы» and the list of extra
        // information are «Вид»'s, and Sources is in More.
        try press(modeButton, "the mode in the score's bar")
        for (label, what) in [("Навигация", "Navigate"), ("Выделение", "Select"), ("Перо", "the Pen")] {
            try need(button(label), "\(what) in the mode's menu")
        }
        try dismissPopover()
        try openView()
        try need(app.switches["Фразы"], "the list of extra information in «Вид», the phrases' marks first")
        try dismissPopover()
        guard try sourcesInMore("on the score") else { throw miss("Sources is not in the score's More") }
        try need(button(beginning: "Играть с"), "the pill's Play")
        // The piano roll and the assistant are the pill's (Andrei's 0.8 test, findings 7 and 8).
        try need(button("Ролл"), "the piano roll in the pill")
        try need(button("Ассистент"), "the assistant in the pill")
        try pageBetweenStrips()
        shot("10-score", settle: 1.5)
        try play("on the piece")
        try stop()
    }

    /// «Пюпитр» (spec score-reading §3.1, v1.7 e-1): the page lies exactly between the two strips, the top strip and the
    /// bottom shelf, each across the page's whole width, so neither covers any of it. The page's frame, for a journey that
    /// checks it stays.
    @discardableResult
    func pageBetweenStrips() throws -> CGRect {
        let top = try need(app.otherElements["ml-top-strip"], "the top strip").frame
        let shelf = try need(app.otherElements["ml-bottom-shelf"], "the bottom shelf").frame
        guard let page = app.webViews.allElementsBoundByIndex.max(by: { $0.frame.height < $1.frame.height })?.frame else {
            throw miss("the score's page is not there")
        }
        let line = "top strip to \(Int(top.maxY)), page \(Int(page.minY))–\(Int(page.maxY)), shelf from \(Int(shelf.minY))"
        guard page.minY >= top.maxY - 1, page.maxY <= shelf.minY + 1, top.width >= page.width, shelf.width >= page.width else {
            throw miss("the page is not between the strips: \(line)")
        }
        print("SCREEN-STRIPS \(tag): \(line)")
        return page
    }

    /// PLAY-04: a selection, its loop, and a new selection while it plays. Цикл is on from the launch and kept with no
    /// selection (Player.cycle), so the first selection finds it on; it follows a new selection while it plays (the playing
    /// goes to its start), stays as it was when the selection changes with it off (T10) and when the selection goes (T11),
    /// and a selection made where there was none turns it on again (T9).
    func selectLoopAndChange() throws {
        try choosePhrase()
        try until("Цикл on with the first selection, as it is from the launch") { $0.on("cycle") }
        try need(selectionMore, "the selection's actions on the shelf (v1.11)")
        try need(button(beginning: "Цикл "), "the pill's Цикл with the selection's bars")
        shot("13-selection-menu")
        try press(selectionMore, "the selection's «Ещё…» on the shelf")
        try need(button("Спросить"), "Ask in the selection's «Ещё…»")
        shot("14-selection-menu-more")
        try dismissPopover()

        try play("on the selection")
        let looping = try until("playing inside the selection") { $0.playing && $0.insideRange }
        try choosePhrase()
        try until("Цикл follows the new selection while it plays: the playing goes to it and loops it (PLAY-04)") {
            $0.playing && $0.on("cycle") && $0["range"] != looping["range"] && $0.insideRange
        }
        try press(button(beginning: "Цикл "), "Цикл")
        try until("Цикл off") { !$0.on("cycle") }
        try choosePhrase()
        try holds(for: 1.5, "Цикл turned on again by a new selection while it was off (PLAY-04)") { !$0.on("cycle") }
        try stop()
        try clearSelection()
        try until("Цикл kept off with the selection gone (PLAY-04)") { !$0.on("cycle") }
        try choosePhrase()
        try until("Цикл on as a selection appeared where there was none (PLAY-04)") { $0.on("cycle") }
        try clearSelection()
    }

    /// SEL-03: in Select a drag begun outside the selection replaces it in one gesture, «Выделение заменено · Вернуть»
    /// says so, and «Вернуть» brings the old one back. (A drag begun inside it extends it, SEL-02: not walked here.)
    func selectByDragAndOver() throws {
        let first = try choosePhrase()
        guard let made = first.span("sel") else { throw miss("no selection made by a drag in Select") }
        let second = try choosePhrase()
        guard let new = second.span("sel"), !new.overlaps(made) else {
            throw WalkMiss(what: "a drag begun outside the selection did not replace it (SEL-03)", probe: second.line)
        }
        try need(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Выделение заменено")).firstMatch, "«Выделение заменено» (SEL-03)")
        try press(button("Вернуть"), "«Вернуть» on the toast (SEL-03)")
        try until("«Вернуть» brings the selection replaced back (SEL-03)") { $0["sel"] == first["sel"] }
        try clearSelection()
    }

    /// ROLL-01, PLAY-03: the roll's drawer keeps its zoom when the selection changes and through Expand; Expand from the
    /// drawer shows the passage as a roll, Play there plays it round and round, and Collapse gives the drawer back; Expand
    /// from the selection's actions opens in the view used last, the roll (Andrei, 2026-11-17), and in the notes it plays inside
    /// the passage. PLAY-01 (the card's playhead dragged by its line) is not walked: the line is drawn in the page, and the
    /// probe does not say where.
    func rollAndExpand() throws {
        try choosePhrase()
        try press(pillRoll(), "the piano roll in the pill")
        try until("the roll drawer open and drawn", timeout: 15) { $0["roll"] == "drawer" && $0["zoom"] != "none" }
        try need(button(beginning: "Потяните"), "the roll drawer's handle")
        let open = try settledZoom("the roll drawer's zoom")
        shot("15-piano-roll", settle: 1)
        try choosePhrase()
        try holds(for: 1.5, "the roll's zoom changed with the selection from \(open) (ROLL-01)") { probe in
            zoomKept(open, probe["zoom"] ?? "none")
        }

        try expandFromDrawer()
        try until("Expand from the drawer shows the passage as a roll", timeout: 8) { $0.on("focus") && $0["as"] == "roll" && $0["roll"] == "focus" }
        try playRoundThePassage()
        try press(button("Свернуть"), "Collapse in Expand's bar")
        try until("Collapse gives the roll drawer back", timeout: 8) { !$0.on("focus") && $0["roll"] == "drawer" && $0["zoom"] != "none" }
        let back = try settledZoom("the roll drawer's zoom after Collapse")
        guard zoomKept(open, back) else { throw miss("Expand changed the roll's zoom from \(open) to \(back) (ROLL-01)") }
        try press(button("Свернуть"), "Collapse on the roll's head")
        try until("the roll drawer put away") { $0["roll"] == "none" }

        try press(selectionAction("Фокус"), "Focus among the selection's actions on the shelf")
        // Expand opened from the selection's actions shows the view Expand was in last, here the roll chosen from the drawer, not
        // always the notes (PLAY-03, Andrei, 2026-11-17).
        try until("Expand from the selection's actions in the view it was in last, the roll", timeout: 8) { $0.on("focus") && $0["as"] == "roll" }
        try press(button("Ноты"), "Notes in Expand's bar")
        try until("Expand from the notes", timeout: 8) { $0.on("focus") && $0["as"] == "notes" }
        try need(button("К странице"), "Back to the page in Expand's bar")
        shot("21-focus", settle: 1.5)
        let playing = try play("in Expand from the notes")
        guard playing.insideRange else { throw WalkMiss(what: "Expand played outside its passage", probe: playing.line) }
        try stop()
        try press(button("К странице"), "Back to the page")
        try until("back on the page") { !$0.on("focus") }
        try clearSelection()
    }

    /// The roll's zoom once it has stayed the same for 1.5 s: the roll reports the bars and octaves in view, which change
    /// while its drawer opens.
    private func settledZoom(_ what: String) throws -> String {
        var last = "none"
        var since = Date()
        let probe = try until("\(what) settled", timeout: 10) { probe in
            let zoom = probe["zoom"] ?? "none"
            if zoom != last {
                last = zoom
                since = Date()
            }
            return zoom != "none" && Date().timeIntervalSince(since) >= 1.5
        }
        return probe["zoom"] ?? "none"
    }

    /// ROLL-01 as the walk can see it. The probe reads the zoom control's rounded numbers, bars and octaves in view
    /// (`barsInView` in Scripts/roll/roll-zoom.ts), not the scale: the bars go 19 → 18 when the roll scrolls to a new
    /// selection at the start of a piece with a short first bar. The zoom is the note width, and the number shown may
    /// differ by one (Andrei, 2026-11-17): the octaves must stay and the bars may move by one. The exact scale is pinned on
    /// the page by the page scenario `roll-zoom-kept`.
    private func zoomKept(_ open: String, _ now: String) -> Bool {
        let was = open.split(separator: "x").compactMap { Int($0) }
        let shown = now.split(separator: "x").compactMap { Int($0) }
        guard was.count == 2, shown.count == 2 else { return false }
        return was[1] == shown[1] && abs(was[0] - shown[0]) <= 1
    }

    /// Expand («Фокус») in the roll drawer's head, or in its More where the head is narrow; the shelf's «Фокус» of the
    /// selection has the same word, so the head's is found by its id and More's inside the menu.
    private func expandFromDrawer() throws {
        let expand = button(id: "ml-roll-focus")
        if expand.exists && expand.isHittable {
            try press(expand, "Expand in the roll drawer")
        } else {
            try press(button(id: "ml-screens-roll-more"), "the roll drawer's More")
            try press(app.collectionViews.buttons["Фокус"].firstMatch, "Expand in the roll drawer's More")
        }
    }

    /// In Expand the pill's Play plays the passage and comes round to its start again (PLAY-03: the passage loops), never
    /// playing outside it.
    private func playRoundThePassage() throws {
        let first = try play("in Expand")
        guard first.insideRange else { throw WalkMiss(what: "Expand played outside its passage (PLAY-03)", probe: first.line) }
        var furthest = first.tick
        try until("Expand's passage played round to its start again (PLAY-03)", timeout: 25) { probe in
            guard probe.playing, probe.insideRange else { return false }
            furthest = max(furthest, probe.tick)
            return probe.tick < furthest - 120
        }
        try stop()
    }

    /// Insights on a phrase, and a way tried from a fact: it sounds as a variation until it is left. The phrase is chosen
    /// whole by its number, both hands: a drag along `selectRow` may run along one staff and select one hand (in 1.7's
    /// «Две рядом» the left hand of bars 7–10, whose facts music-core offers no Try on).
    func insightsAndTry() throws {
        try pickPhrase(2)
        try press(button("Инсайты"), "Insights")
        try need(button(beginning: "Спросить ассистента"), "the Insights sheet")
        let tryIt = button("Попробовать")
        try need(tryIt, "Try on a fact of the phrase", timeout: 20)
        shot("16-insights", settle: 1)
        try press(tryIt, "Try")
        let way = button(id: "ml-screens-try-way")
        try need(way, "a way to try")
        shot("18-insights-try")
        try press(way, "a way to try")
        try until("the way tried sounds as a variation", timeout: 15) { $0.on("variation") }
        try need(button("Отказаться"), "Leave on the variation tried")
        shot("19-insights-variation", settle: 1)
        try press(button("Отказаться"), "Leave")
        try until("the variation left", timeout: 8) { !$0.on("variation") }
        if probe()?.playing == true { try stop() }
        try press(button("Инсайты"), "Insights again")
        try gone(button(beginning: "Спросить ассистента"), "the Insights sheet")
        try clearSelection()
    }

    /// The doors (v1.15 «Путь фразы», plan item 1): a phrase chosen by its number has «Как сыграть», «Понять», «Своё» and
    /// «Дальше», on the shelf or, where it is short, in its «Ещё…» (E-shelf-2); «Как сыграть» opens Insights; «Дальше»
    /// moves the selection on to the next phrase («К фразе 3»). With nothing selected the shelf has the piece's doors,
    /// «Карта пьесы» first (plan item 3), or in its «⋯» where it is short (E-doors-13).
    func doorsAndNext() throws {
        let picked = try pickPhrase(2)
        try need(selectionMore, "the selection's «Ещё…» on the shelf")
        let doors = [("howToPlay", "Как сыграть"), ("understand", "Понять"), ("own", "Своё"), ("next", "Дальше")]
        var inMore: [String] = []
        for (id, word) in doors {
            let door = button(id: "ml-door-\(id)")
            guard door.exists else { inMore.append(word); continue }
            guard door.label == word else { throw miss("the door «\(door.label)» where «\(word)» stands") }
        }
        if !inMore.isEmpty {
            try press(selectionMore, "the selection's «Ещё…», for the doors the shelf has no room for")
            for word in inMore { try need(button(word), "the door «\(word)» in «Ещё…» (E-shelf-2)") }
            try dismissPopover()
        }
        shot("13-doors")

        try press(selectionAction("Как сыграть"), "the door «Как сыграть»")
        try need(button(beginning: "Спросить ассистента"), "the Insights sheet «Как сыграть» opens")
        try press(button("Инсайты"), "Insights in the bar, which closes the sheet")
        try gone(button(beginning: "Спросить ассистента"), "the Insights sheet")

        guard let from = picked.span("sel") else { throw miss("no span for phrase 2") }
        try press(selectionAction("Дальше"), "the door «Дальше»")
        try pressRow(button("К фразе 3"), "«К фразе 3» in «Дальше», the phrase chosen being one exactly")
        let moved = try until("«Дальше» moves the selection to phrase 3") { $0.span("sel").map { $0.lowerBound >= from.upperBound - 1 } ?? false }
        guard moved["sel"] != picked["sel"] else { throw WalkMiss(what: "«Дальше» left the selection where it was", probe: moved.line) }
        try clearSelection()

        let map = button(id: "ml-door-map")
        if map.exists {
            guard map.label == "Карта пьесы" else { throw miss("the piece's door «\(map.label)» where «Карта пьесы» stands") }
        } else {
            try press(button(id: "ml-pill-more"), "the shelf's «⋯», which holds the piece's doors it has no room for")
            try need(button("Карта пьесы"), "«Карта пьесы» in the shelf's «⋯» (E-doors-13)")
            try dismissPopover()
        }
    }

    /// «Сам» (v1.18 «Сначала сам», plan item 8): phrase 1 chosen by its number, the door «Сам», on the shelf or in its
    /// «Ещё…», closes its notes (the probe's `closed`) and opens Insights on the lens «Сам»: «Открыть ноты» atop it and the
    /// advice; two hints opened, «Куда идёт мелодия» and «Первая нота» where music-core offers them, else «Ритм», which it
    /// always does, each found apart from the filter chips and checked by its word; «Открыть ноты» shows every note and
    /// offers «Закрыть снова».
    func tryFirst() throws {
        try pickPhrase(1)
        let door = button(id: "ml-door-tryFirst")
        if door.exists {
            guard door.label == "Сам" else { throw miss("the door «\(door.label)» where «Сам» stands") }
            try press(door, "the door «Сам»")
        } else {
            try pressRow(selectionAction("Сам"), "the door «Сам» in «Ещё…» (E-shelf-2)")
        }
        try until("the phrase's notes closed by «Сам»", timeout: 10) { ($0.int("closed") ?? 0) > 0 }
        let open = try need(button(id: "ml-self-open"), "«Открыть ноты» atop the lens «Сам»", timeout: 10)
        guard open.label == "Открыть ноты" else { throw miss("«\(open.label)» where «Открыть ноты» stands") }
        try need(said("Послушайте, не играя, и напойте"), "the lens's advice")
        try need(button(id: "ml-self-hint-rhythm"), "the hints, «Ритм» always among them", timeout: 10)
        let offered = [("contour", "Куда идёт мелодия"), ("firstNote", "Первая нота"), ("rhythm", "Ритм")]
        for (id, word) in offered.filter({ button(id: "ml-self-hint-\($0.0)").exists }).prefix(2) {
            let hint = button(id: "ml-self-hint-\(id)")
            guard hint.label == word else { throw miss("the hint «\(hint.label)» where «\(word)» stands") }
            try press(hint, "the hint «\(word)»")
            try gone(hint, "the hint «\(word)»'s closed row after its tap opened it")
        }
        shot("17-try-first")

        try press(open, "«Открыть ноты»")
        try until("every note shown after «Открыть ноты»") { $0.int("closed") == 0 }
        try need(button("Закрыть снова"), "«Закрыть снова» after «Открыть ноты»")
        try press(button("Инсайты"), "Insights in the bar, which closes the sheet")
        try gone(button(beginning: "Спросить ассистента"), "the Insights sheet")
        try clearSelection()
    }

    /// INK-01, the half the simulator sees: with the Pen a stroke writes and the page stands; the eraser drawn over it takes
    /// it away. The simulator has no stylus and runs with «Только Apple Pencil» off, where every pointer acts as a finger and
    /// a finger writes with the Pen (InputRules), as INK-01 says; «a finger scrolls» holds with the setting on, on the device.
    /// A stroke is kept in the Pen's queue, after the page anchors it and music-core adds it (PenModel.keep): it is waited
    /// for as work, not as a control just shown. The screenshot run 47529724477 stopped here in light landscape and portrait
    /// with the stroke drawn and Undo still off (not yet in the Pen's history) at the 5 s that `until` waits by default;
    /// the probe's `undo` now says which half a miss stopped in. Run 47577473137 (portrait dark) stopped with the stroke drawn
    /// only four fifths of its way and never cleared, `undo=0` after 20 s (#939): its end reached neither the pen's keeping
    /// nor its cancel; the probe's `stroke` (ScreensProbe.stroke) says whether the gesture's end never came or the gesture
    /// was reset without it.
    func penAndEraser() throws {
        try placePlayheadAside()
        try chooseMode("pen")
        let before = try until("the Pen on") { $0.on("pen") }
        try choose(button("Карандаш"), "the pencil in the pen's palette")
        let from = CGVector(dx: 0.30, dy: 0.42)
        let to = CGVector(dx: 0.36, dy: 0.62)
        stroke(from: from, to: to)
        let written = try until("a stroke written with the Pen and kept (the black playhead at \(before.tick) before it)", timeout: 20) {
            ($0.int("ink") ?? 0) > (before.int("ink") ?? 0)
        }
        guard written["scroll"] == before["scroll"] else {
            throw WalkMiss(what: "the Pen's stroke scrolled the page from \(before["scroll"] ?? "?") (INK-01)", probe: written.line)
        }
        shot("28-pen-palette")
        try choose(button("Ластик"), "the eraser in the pen's palette")
        stroke(from: from, to: to)
        try until("the stroke erased", timeout: 20) { ($0.int("ink") ?? 0) < (written.int("ink") ?? 0) }
        try press(button("Убрать карандаш"), "Put the pen away")
        try until("the Pen off") { !$0.on("pen") }
    }

    /// The black playhead put on a beat across the page from where the Pen's strokes start, by a tap in Navigate (a tap on a
    /// beat moves it there). With the Pen a finger that presses within reach of the playhead's handle (InputRules.handleReach)
    /// drags the playhead and writes nothing, and the journeys before leave it wherever their playing stopped (run 4: the
    /// stroke wrote nothing, most likely begun at the handle, which Insights' variation had left in the selection beside the
    /// stroke's start). A tap that selected instead (the page not yet in Navigate) is a miss, not a pass.
    private func placePlayheadAside() throws {
        if probe()?["mode"] != "navigate" {
            try chooseMode("navigate")
            try until("Navigate chosen") { $0["mode"] == "navigate" }
        }
        let before = probe()?.tick
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.80, dy: Self.selectRow)).tap()
        try until("the black playhead on the beat tapped in Navigate, nothing selected") {
            !$0.playing && $0.tick != before && $0["sel"] == "none"
        }
    }

    /// A tap on the notes beside an open popover only closes it (E-popover-1, the lead's decision 6 of v1.17). In Navigate a
    /// tap on a beat moves the black playhead there: with nothing open, a tap aside and then one beside «Вид» each move it,
    /// so both land on the notes; with «Вид» open, the same tap beside it closes it, and the playhead and the selection stay
    /// where the tap aside left them. Before, the notes took the tap and the popover stayed (PR #964).
    func tapBesidePopover() throws {
        if probe()?["mode"] != "navigate" {
            try chooseMode("navigate")
            try until("Navigate chosen") { $0["mode"] == "navigate" }
        }
        let window = app.windows.firstMatch
        let aside = window.coordinate(withNormalizedOffset: CGVector(dx: 0.80, dy: Self.selectRow))
        // Left of «Вид»'s popover, which hangs under its button in the bar's right half, on the first page's row of notes.
        let beside = window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: Self.selectRow))
        aside.tap()
        pause(1)
        let atAside = try until("the black playhead on the beat tapped aside, nothing selected") { !$0.playing && $0["sel"] == "none" }
        beside.tap()
        try until("with nothing open, the tap beside «Вид» moves the black playhead: it lands on the notes") { $0.tick != atAside.tick }
        aside.tap()
        let before = try until("the black playhead back on the beat aside") { $0.tick == atAside.tick && $0["sel"] == "none" }
        try openView()
        beside.tap()
        try gone(app.otherElements["PopoverDismissRegion"], "«Вид» after a tap on the notes beside it (E-popover-1)")
        try holds(for: 1.5, "a tap on the notes beside an open popover only closes it: the playhead and the selection stay (E-popover-1)") {
            $0.tick == before.tick && $0["sel"] == before["sel"]
        }
    }

    /// The assistant's panel opened from More on the whole piece, and closed; then the pill's assistant opens it and closes
    /// it.
    func assistantPanel() throws {
        try press(more, "More")
        try press(button("Спросить о пьесе"), "Ask about the piece in More")
        try until("the assistant's panel open") { $0.on("assistant") }
        try need(button("Новый разговор"), "the assistant's panel")
        shot("35-assistant", settle: 1)
        try press(button("Закрыть"), "Close on the assistant's panel")
        try until("the assistant's panel closed") { !$0.on("assistant") }
        // The pill's assistant opens the panel again and closes it (Andrei's 0.8 test, finding 8).
        try press(button("Ассистент"), "the assistant in the pill")
        try until("the pill's assistant opens the panel") { $0.on("assistant") }
        try press(button("Ассистент"), "the assistant in the pill again")
        try until("the pill's assistant closes the panel") { !$0.on("assistant") }
    }

    /// «Ещё» and Settings without repeats (v1.12 plan item 7, the lead's decision 4): More holds actions only, no switch of
    /// «Вид»'s and no licences' small print; «Вид» has the phrases apart from extra information, which the example has none
    /// of, so no switch for it; Settings has seven sections, none of which names itself again on its page, «Инструмент»
    /// holds «Моя рука» and «Моя гитара», and «О приложении» the licences. Since v1.13 (plan item 4) «Аккаунт» says where
    /// scans go in one line, «Распознавание», with no engine to choose, and a long press on the version shows «Для
    /// проверки», with the engine, and another hides it again.
    func moreAndSettings() throws {
        try press(more, "More in the score's bar")
        try need(button("Все настройки"), "More open")
        for word in ["Жесты", "Спросить о пьесе"] {
            try need(button(word), "«\(word)» in More")
        }
        // The switches 1.10's More repeated from ⓘ, and «Мои правки», are «Вид»'s.
        for word in ["Фразы", "Показывать", "Карандаш", "Закладки", "Аппликатура", "Мои правки"] where app.switches[word].exists {
            throw miss("the switch «\(word)» in More")
        }
        if said("Salamander").exists { throw miss("the licences' small print in More") }
        try dismissPopover()

        try openView()
        try need(app.switches["Фразы"], "the phrases' marks in «Вид»")
        // The example has no extra information only while no journey before this one gives it a version or a flag: one that
        // does moves this line to «Показывать» with its kinds.
        try need(app.staticTexts["У этой пьесы пока нет дополнительной информации."], "«Вид» saying the example has no extra information")
        if app.switches["Показывать"].exists { throw miss("«Показывать» in «Вид» for a piece with no extra information") }
        try dismissPopover()

        try press(more, "More in the score's bar")
        try pressRow(button("Все настройки"), "All settings in More")
        let pane = try need(app.otherElements["ml-settings-pane"], "the Settings sheet")
        let sections = [("score", "Ноты"), ("layers", "Пометки и слои"), ("roll", "Ролл"), ("instrument", "Инструмент"),
                        ("appearance", "Оформление"), ("account", "Аккаунт"), ("about", "О приложении")]
        for (id, word) in sections {
            try pressSettingsTab(id, word)
            if pane.staticTexts.matching(NSPredicate(format: "label ==[c] %@", word)).firstMatch.exists {
                throw miss("the section «\(word)» names itself again on its page")
            }
        }
        for gone in ["Подсказки", "Моя гитара", "Моя рука"] where button(gone).exists {
            throw miss("the section «\(gone)», joined to another since v1.12")
        }
        try pressSettingsTab("instrument", "Инструмент")
        for heading in ["Моя рука", "Моя гитара"] {
            try need(pane.staticTexts.matching(NSPredicate(format: "label ==[c] %@", heading)).firstMatch, "«\(heading)» in «Инструмент»")
        }
        try pressSettingsTab("account", "Аккаунт")
        try need(said("Распознавание"), "«Распознавание» in «Аккаунт»")
        if said("Движок").exists { throw miss("the engine's choice in «Аккаунт», «Для проверки»'s since v1.13") }
        try pressSettingsTab("about", "О приложении")
        let testing = app.otherElements["ml-about-testing"]
        let version = app.descendants(matching: .any).matching(identifier: "ml-about-version").firstMatch
        try settled(version, "the version in «О приложении»")
        if testing.exists {
            // Kept on this iPad: a walk stopped while it was shown left it so.
            version.press(forDuration: 1.2)
            try gone(testing, "«Для проверки» hidden by a long press on the version")
        }
        version.press(forDuration: 1.2)
        try need(testing, "«Для проверки» after a long press on the version")
        try need(testing.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Движок")).firstMatch, "the engine's choice in «Для проверки»")
        shot("34-settings-testing", settle: 1)
        version.press(forDuration: 1.2)
        try gone(testing, "«Для проверки» after a second long press")
        try need(said("Salamander"), "the piano's licence in «О приложении»")
        try need(said("SIL Open Font License"), "the fonts' licence in «О приложении»")
        try need(said("GNU AGPL"), "the scan server's licence in «О приложении»")
        shot("34-settings-about", settle: 1)
        try press(button("Закрыть настройки"), "Close settings")
        try gone(pane, "the Settings sheet")
    }

    /// A section of the Settings sheet pressed where it stands. In portrait (an iPad mini, large type) the sections are tabs
    /// in a row that scrolls sideways, so a tab outside the row's view is swiped toward it first, at most three times.
    private func pressSettingsTab(_ id: String, _ word: String) throws {
        let what = "the section «\(word)» in Settings"
        let tab = try need(button(id: "ml-settings-\(id)"), what)
        let row = app.scrollViews.containing(.button, identifier: "ml-settings-\(id)").firstMatch
        for _ in 0..<3 where !tab.isHittable && row.exists {
            if tab.frame.midX > row.frame.midX { row.swipeLeft() } else { row.swipeRight() }
            pause(0.5)
        }
        try press(tab, what)
    }

    /// The other places of the score for the mockups: «Вид» with the list of extra information, the phrases' marks first,
    /// a bookmark, the Contents, More and Settings, Sources; then back to the library with the example's card.
    func otherPlaces() throws {
        try openView()
        try need(app.switches["Фразы"], "the phrases' marks in «Вид»'s list (the phrases spec, v1.2)")
        shot("12-extra-phrases")
        try dismissPopover()

        try choosePhrase()
        try press(selectionAction("Закладка"), "Bookmark in the selection's «Ещё…»")
        try need(button("Готово"), "the new bookmark's card")
        shot("22-bookmark-card", settle: 1)
        try press(button("Готово"), "Done on the bookmark's card")
        shot("24-marks-on-page", settle: 1)
        try clearSelection()

        try press(title, "the title, which opens the Contents")
        try need(button("Страницы"), "the Contents drawer")
        shot("25-contents", settle: 1)
        // The chips scroll sideways: where Notes is off the drawer's width, its picture is not taken.
        let notes = button("Заметки")
        if notes.exists && notes.isHittable {
            notes.tap()
            shot("26-contents-notes")
        }
        try press(button("Страницы"), "Pages in the Contents")
        shot("27-contents-pages", settle: 2)
        try press(title, "the title again")

        try press(more, "More")
        try need(button("Все настройки"), "All settings in More")
        shot("30-more")
        try press(button("Все настройки"), "All settings")
        try need(button("Закрыть настройки"), "the Settings sheet")
        shot("32-settings", settle: 1)
        try press(button("Оформление"), "Appearance in Settings")
        shot("33-settings-appearance")
        try press(button("Закрыть настройки"), "Close settings")

        try openSources("on the score")
        shot("50-sources", settle: 1)
        try press(button("Закрыть другие версии"), "Close Sources")

        try press(button("Библиотека"), "the library's panel over the notes")
        try need(button("Добавить пьесу"), "the panel with «Продолжить» and the pieces")
        shot("04-library", settle: 2)
        try press(button("Вся библиотека"), "the whole library")
        try need(button("К нотам"), "the whole library, with the way back to the notes")
        shot("05-library-all", settle: 2)
    }
}
