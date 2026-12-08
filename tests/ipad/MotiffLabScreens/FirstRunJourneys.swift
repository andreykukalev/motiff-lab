import XCTest

/// The first minutes of a new player (v1.12 plan item 5), checked on every walk and photographed when the pictures are
/// asked for: the first-launch page with Für Elise first and the ways in, «Добавить пьесу»'s menu, then the three first
/// hints on Für Elise, each done as it says, and «Жесты» in More.
extension Walk {
    /// The first-launch page (the lead's decision 1): «Начать с «К Элизе»» and the four ways in as cards; «Добавить пьесу»
    /// opens the same ways at once as a menu, not a sheet over the cards, and a tap outside closes it.
    func firstPage() throws {
        try need(button(id: "ml-first-demo"), "«Начать с «К Элизе»» on the first-launch page", timeout: 20)
        for way in ["file", "folder", "photos", "recording"] {
            try need(button(id: "ml-first-\(way)"), "the way in «\(way)» as a card")
        }
        shot("02-library-empty")
        try press(button("Добавить пьесу"), "«Добавить пьесу»")
        let demo = button("Демо-пьеса «К Элизе»")
        try need(demo, "«Добавить пьесу»'s menu, the example after the ways in")
        shot("03-add-piece")
        // At the page's left margin, where no card is: a tap outside a menu only closes it.
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.98)).tap()
        try gone(demo, "«Добавить пьесу»'s menu after a tap outside it")
    }

    /// The first hints (the lead's decision 2), on the example launched with them as the iPad keeps them (`Start.hints`):
    /// brought back from «Жесты» in More if an earlier walk left them gone. One at a time in the top strip, the page between
    /// the strips: playing ends the first, a selection the second, Insights the third, opened by the door it names, «Понять»
    /// (v1.15); none is left after.
    func firstHints() throws {
        try press(more, "More in the score's bar")
        try pressRow(button("Жесты"), "«Жесты» in More")
        let again = button(id: "ml-gestures-show-hints")
        try need(again, "the «Жесты» sheet")
        shot("74-gestures", settle: 1)
        if again.isEnabled {
            // It ends the list of gestures, below the sheet's fold in landscape: scrolled to, as a finger would.
            let list = app.scrollViews.containing(.button, identifier: "ml-gestures-show-hints").firstMatch
            for _ in 0..<4 where !again.isHittable { list.swipeUp(); pause(0.5) }
            try press(again, "«Показать подсказки снова»")
        } else {
            // A fresh iPad has no hint gone, so «Показать подсказки снова» is dimmed: the sheet's own close.
            try press(button("Закрыть"), "the «Жесты» sheet's close")
        }
        try gone(again, "the «Жесты» sheet")

        let playHint = element(id: "ml-first-hint-play")
        try need(playHint, "the first hint, play from here")
        let page = try pageBetweenStrips()
        shot("75-hint-play", settle: 1)
        try play("as the first hint says")
        // The second comes first: if it is there and the first too, the first is still in the tree, not still shown.
        let selectHint = element(id: "ml-first-hint-select")
        try need(selectHint, "the second hint, select, while it plays")
        try gone(playHint, "the first hint once the music played")
        // E-first-11: the strip keeps its height as one hint gives way to the next, so the page is not laid out again
        // under the moving playhead.
        pause(0.5)
        let playing = try pageBetweenStrips()
        guard playing.integral == page.integral else { throw miss("the page moved as the second hint came: \(page) before Play, \(playing) after") }
        try stop()
        shot("76-hint-select", settle: 1)
        try choosePhrase()
        try gone(selectHint, "the second hint once bars were selected")

        let insightsHint = element(id: "ml-first-hint-insights")
        try need(insightsHint, "the third hint, Insights")
        shot("77-hint-insights", settle: 1)
        guard insightsHint.label.contains("«Понять»") else { throw miss("the third hint does not name the doors: «\(insightsHint.label)»") }
        try press(selectionAction("Понять"), "the door «Понять», as the third hint says")
        try need(button(beginning: "Спросить ассистента"), "the Insights sheet")
        try gone(insightsHint, "the third hint once Insights opened")
        try press(button("Инсайты"), "Insights again")
        try gone(button(beginning: "Спросить ассистента"), "the Insights sheet")
        try clearSelection()
        shot("78-hints-done", settle: 1)
    }

    /// «Знакомство» (v1.15 doors, part 3), launched to see it (`Start.intro`): on the example's first open one line in the
    /// top strip says the piece in music-core's numbers, with «Целиком», «Карта пьесы», «С фразы 1» and «Я её знаю»; «С
    /// фразы 1» selects the first phrase and the line goes with the first selection, the page between the strips.
    func pieceIntro() throws {
        let line = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'ml-intro' AND label CONTAINS 'Новых тактов'")).firstMatch
        try need(line, "«Знакомство» in the top strip with the piece's new bars, on its first open", timeout: 20)
        for (id, word) in [("whole", "Целиком"), ("map", "Карта пьесы"), ("known", "Я её знаю")] {
            let way = try need(button(id: "ml-intro-\(id)"), "«\(word)» in «Знакомство»")
            guard way.label == word else { throw miss("«\(way.label)» in «Знакомство» where «\(word)» stands") }
        }
        try pageBetweenStrips()
        shot("79-piece-intro", settle: 1)
        try press(button(id: "ml-intro-phrase"), "«С фразы 1» in «Знакомство»")
        try until("«С фразы 1» selects the first phrase") { $0.span("sel") != nil }
        try gone(element(id: "ml-intro"), "«Знакомство» once a selection is made")
        try clearSelection()
        if element(id: "ml-intro").exists { throw miss("«Знакомство» came back after the selection went") }
    }
}
