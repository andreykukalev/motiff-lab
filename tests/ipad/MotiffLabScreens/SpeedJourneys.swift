import XCTest

/// The places of 1.19's screens the speed tests (SpeedUITests) go to, and what shows an action there done: a library of
/// many pieces, its panel's lines and search, the panels of the score's bar. Thin on purpose: it goes with the old
/// interface in stage 1 of 2.0, while the harness (Speed.swift) stays.
extension Walk {
    /// The search in the library's panel.
    var librarySearch: XCUIElement { app.textFields["Поиск по библиотеке"] }

    /// A library of `copies` pieces with notes and a PDF each besides the one it opens on, on its notes, filled as
    /// SwitchUITests fills one (`-ml-screens-copies`).
    func openLibrary(of copies: Int) throws {
        guard let file = ScreensPdf.write(name: "Elise-speed.pdf") else { throw miss("no PDF written for the library") }
        launch(["-ml-screens-reset", "-ml-screens-both", "-ml-screens-open", file.path, "-ml-screens-copies", String(copies)])
        try until("a piece of the library open on its notes", timeout: 180) { $0.screen == "score" && $0.ready }
    }

    /// The library's panel over the notes, from «Библиотека» in the bar, with its lines.
    func libraryPanel() throws {
        try press(button("Библиотека"), "«Библиотека» in the bar")
        try need(librarySearch, "the library's panel", timeout: 30)
        _ = try libraryLine()
    }

    /// A piece's line in the library's panel other than the piece on screen: the lowest line wholly in view below the
    /// search (1.19's panel: a button per piece with its title, Für Elise's copies here, the one on screen selected). Its
    /// frame, once the panel has one.
    func libraryLine(timeout: TimeInterval = 120) throws -> CGRect {
        let search = try settled(librarySearch, "the library's search")
        let start = Date()
        repeat {
            if let line = lowestLine(below: search) { return line }
            pause(0.5)
        } while Date().timeIntervalSince(start) < timeout
        throw miss("no piece's line in the library's panel")
    }

    /// One snapshot of the screen, searched for the lowest line.
    private func lowestLine(below search: CGRect) -> CGRect? {
        guard let screen = try? app.snapshot() else { return nil }
        var lowest: CGRect?
        func visit(_ node: XCUIElementSnapshot) {
            let frame = node.frame
            if node.elementType == .button, !node.isSelected, node.label.contains("Elise"), frame.minY > search.maxY,
               frame.minX < search.maxX, frame.maxY < screen.frame.maxY - 4, frame.minY > (lowest?.minY ?? 0) {
                lowest = frame
            }
            node.children.forEach(visit)
        }
        visit(screen)
        return lowest
    }

    func closeLibrary() throws {
        try press(button("Закрыть библиотеку"), "Close the library")
        try gone(librarySearch, "the library's panel")
    }

    /// «Все настройки» in More, More opened and still: where a tap opens the Settings sheet.
    func settingsRow() throws -> CGRect {
        try press(more, "More in the bar")
        let row = try need(button("Все настройки"), "All settings in More")
        pause(0.5)
        return row.frame
    }

    func closeSettings() throws {
        try press(button("Закрыть настройки"), "Close settings")
        try gone(app.otherElements["ml-settings-pane"], "the Settings sheet")
    }

    /// Insights in the bar, a phrase selected first (by its number) when nothing is: Insights shows the selection's facts.
    func insightsButton() throws -> CGRect {
        if probe()?.span("sel") == nil { try pickPhrase(2) }
        return try settled(button("Инсайты"), "Insights in the bar")
    }

    func closeInsights() throws {
        try press(button("Инсайты"), "Insights again")
        try gone(button(beginning: "Спросить ассистента"), "the Insights sheet")
    }
}
