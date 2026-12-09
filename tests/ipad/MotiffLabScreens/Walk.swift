import UIKit
import XCTest

/// A step of a journey that did not hold: the control or screen the walk expected, and the app's probe line then.
struct WalkMiss: Error, CustomStringConvertible {
    let what: String
    let probe: String?

    var description: String { what + (probe.map { " · probe: \($0)" } ?? "") }
}

/// The app's own state as its Debug probe says it (`ScreensProbe.line()`, read from the element `ml-screens-probe`):
/// `screen=score ready=1 … sel=480-2400 range=480-2400 focus=0 … play=stopped tick=0 cycle=1 …`.
struct Probe {
    let line: String
    private let fields: [String: String]

    init(_ line: String) {
        self.line = line
        var fields: [String: String] = [:]
        for word in line.split(separator: " ") {
            guard let equals = word.firstIndex(of: "=") else { continue }
            fields[String(word[..<equals])] = String(word[word.index(after: equals)...])
        }
        self.fields = fields
    }

    subscript(_ name: String) -> String? { fields[name] }

    func on(_ name: String) -> Bool { fields[name] == "1" }

    func int(_ name: String) -> Int? { fields[name].flatMap { Int($0) } }

    /// A span in ticks, `480-2400`; nil for `none`.
    func span(_ name: String) -> Range<Int>? {
        let ends = (fields[name] ?? "").split(separator: "-").compactMap { Int($0) }
        guard ends.count == 2, ends[0] < ends[1] else { return nil }
        return ends[0]..<ends[1]
    }

    var screen: String { fields["screen"] ?? "" }
    var ready: Bool { on("ready") }
    var playing: Bool { fields["play"] == "playing" }
    var tick: Int { int("tick") ?? -1 }

    /// The playing tick inside what Play takes for the selection (in Expand, its passage).
    var insideRange: Bool { span("range")?.contains(tick) ?? false }

    /// The last switch of views by the app's own clock (`phases=name@ms,…`, last in the line): each phase in seconds from
    /// the press, in the order they came; none before any switch.
    var phases: [(name: Substring, at: TimeInterval)] {
        guard let listed = line.components(separatedBy: "phases=").dropFirst().last else { return [] }
        return listed.split(separator: ",").compactMap { mark -> (name: Substring, at: TimeInterval)? in
            let parts = mark.split(separator: "@")
            guard parts.count == 2, let at = Double(parts[1]) else { return nil }
            return (parts[0], at / 1000)
        }
    }

    /// The last switch's phase `name`, in seconds from the press; nil where it did not come.
    func phase(_ name: String) -> TimeInterval? {
        phases.first { $0.name == name }?.at
    }

    /// The last switch of views by the app's own clock, in seconds from the press: «shown», the view on screen, live or the
    /// notes' last picture (the phase `picture`), and «live», the view ready to take touches, its last phase but those the
    /// switch does not wait for: the notes' picture asked on the way to the PDF (`snap…`) and the roll's page (`roll…`)
    /// (the lead's decision 3 of 1.12); nil before any switch.
    var switchTimes: (shown: TimeInterval, live: TimeInterval)? {
        let own = phases.filter { !$0.name.hasPrefix("snap") && !$0.name.hasPrefix("roll") }
        guard let live = own.map(\.at).max() else { return nil }
        return (phase("picture") ?? live, live)
    }
}

/// The app as the walk drives it (ScreensUITests): launched in Russian in one appearance, the place a journey starts from,
/// the probe, and the steps a journey takes. A step that does not find what it expects throws `WalkMiss`.
@MainActor
final class Walk {
    /// Where a journey starts or ends: the app just launched with no pieces, the example piece open on its score with
    /// nothing over the page, a piece with notes and its PDF open on its notes, a PDF piece, the library with pieces, a
    /// piece that is only its recording, or the example piece launched with the first hints as the iPad keeps them.
    enum Start: Equatable {
        case fresh, example, notesAndPdf, pdf, library, recording, hints, intro
    }

    let tag: String
    private let theme: String
    private unowned let test: XCTestCase
    private(set) var app = XCUIApplication()
    /// Where the app is between journeys; nil after a journey failed, so the next one launches again.
    var state: Start?
    /// Whether the pictures for the mockups are asked for (SCREENS_DIR): without them a journey takes none and waits for
    /// nothing to settle.
    let pictures = !(ProcessInfo.processInfo.environment["SCREENS_DIR"] ?? "").isEmpty
    /// Drags made by `choosePhrase`, so that each starts outside the selection the one before made.
    private var drags = 0

    init(tag: String, dark: Bool, test: XCTestCase) {
        self.tag = tag
        theme = dark ? "night" : "daylight"
        self.test = test
    }

    // MARK: - Launching

    /// The app launched again with `arguments`, in Russian and the walk's appearance. «Вид страницы»'s turning and concert
    /// mode, which a journey changes and the iPad keeps (PageViewSettings), are read as their defaults at every launch (the
    /// launch's arguments come before what is kept): a journey that stops in concert mode or «Лентой» leaves the next
    /// launch as the walk expects it, while a journey can still choose them for the rest of its launch. The first hints on
    /// Für Elise (v1.12, `FirstHints`) are read as all gone the same way, so every journey sees the page as it always did;
    /// only the hints' journey launches with `hints` and sees them as the iPad keeps them.
    func launch(_ arguments: [String], hints: Bool = false) {
        app.terminate()
        app = XCUIApplication()
        let hintsGone = hints ? [] : ["-motiff.firstHints.done", "(play, select, insights, place)"]
        app.launchArguments = ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU", "-motiff.settings", "{\"appearance.theme\" = \"\(theme)\";}",
                               "-motiff.pageView.turning", "pages", "-motiff.pageView.concert", "NO", "-ml-screens"] + hintsGone + arguments
        app.launch()
        state = nil
    }

    /// The app brought to where a journey starts: launched again unless it is there already.
    func arrive(at start: Start) throws {
        guard state != start else { return }
        switch start {
        case .fresh:
            launch(["-ml-screens-reset"])
        case .example:
            launch(["-ml-screens-reset"])
            try openExample()
        case .hints:
            launch(["-ml-screens-reset"], hints: true)
            try openExample()
        case .intro:
            // «Знакомство» (v1.15) is offered only with this (ScreensHook.intro), on the example's first open; the files it
            // was shown for are read as none, as the first hints are read as all gone, since `-ml-screens-reset` removes
            // the projects but not what the iPad keeps, and the example comes back under the same file name.
            launch(["-ml-screens-reset", "-ml-screens-intro", "-motiff.pieceIntro.done", "()"])
            try openExample()
        case .notesAndPdf:
            guard let file = ScreensPdf.write(name: "Elise-notes.pdf") else { throw miss("no PDF written for the piece with notes") }
            launch(["-ml-screens-reset", "-ml-screens-both", "-ml-screens-open", file.path])
            try until("the piece with notes and its PDF open on its notes", timeout: 120) { $0.screen == "score" && $0.ready }
        case .pdf:
            guard let file = ScreensPdf.write() else { throw miss("no PDF written") }
            launch(["-ml-screens-reset", "-ml-screens-open", file.path])
            try until("the PDF piece open", timeout: 60) { $0.screen == "pdf" && $0.ready }
        case .recording:
            guard let file = ScreensRecording.write() else { throw miss("no recording written") }
            launch(["-ml-screens-reset", "-ml-screens-recording", "-ml-screens-open", file.path])
            try need(element("Волна записи"), "the recording's waveform on its screen", timeout: 60)
        case .library:
            // The app opens on the piece left last (spec library-on-call §1); «Библиотека» calls the library over it.
            launch([])
            try need(button("Библиотека"), "the piece left last, open again", timeout: 60)
            try press(button("Библиотека"), "the library over the piece")
            try need(button("Добавить пьесу"), "the library", timeout: 20)
        }
        state = start
    }

    /// The example piece from the empty library, as a player first opens it: the first-launch page's first card, «Начать с
    /// «К Элизе»» (spec library-on-call §4, v1.12 the lead's decision 1).
    func openExample() throws {
        let demo = button(id: "ml-first-demo")
        try need(demo, "«Начать с «К Элизе»» on the first-launch page", timeout: 20)
        try press(demo, "the example piece")
        try until("the example piece's score drawn", timeout: 60) { $0.screen == "score" && $0.ready }
    }

    /// Any element by its accessibility id (a first hint's words, which are no button).
    func element(id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    // MARK: - The probe

    /// One query of the accessibility tree (a snapshot), not two: `exists` and then `label` would each take one.
    func probe() -> Probe? {
        guard let element = try? app.descendants(matching: .any)["ml-screens-probe"].snapshot() else { return nil }
        return Probe(element.label)
    }

    /// Waits until the probe says `holds`; the probe then, or a miss naming `what` with the last line read.
    @discardableResult
    func until(_ what: String, timeout: TimeInterval = 5, _ holds: (Probe) -> Bool) throws -> Probe {
        let start = Date()
        var last: Probe?
        repeat {
            if let probe = probe() {
                last = probe
                if holds(probe) { return probe }
            }
            pause(0.25)
        } while Date().timeIntervalSince(start) < timeout
        throw WalkMiss(what: "\(what): not so after \(Int(timeout)) s", probe: last?.line)
    }

    /// The probe says `holds` all along for `seconds`; a miss at the first line that does not.
    func holds(for seconds: TimeInterval, _ what: String, _ holds: (Probe) -> Bool) throws {
        let start = Date()
        repeat {
            if let probe = probe(), !holds(probe) { throw WalkMiss(what: what, probe: probe.line) }
            pause(0.25)
        } while Date().timeIntervalSince(start) < seconds
    }

    func miss(_ what: String) -> WalkMiss {
        WalkMiss(what: what, probe: probe()?.line)
    }

    // MARK: - Controls

    func button(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    func button(beginning prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    func button(id: String) -> XCUIElement {
        app.buttons.matching(identifier: id).firstMatch
    }

    /// Any element by its label, whatever its kind (a waveform, a cover over the pages).
    func element(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    /// Any element whose label holds `words` (a line of text with links, read whole).
    func said(_ words: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    /// An option of a segmented choice (SegmentedChoice, «По страницам | Лентой»): by its word, or,
    /// where the choice's own name stands on each of its options (the label set on the choice's row), the option at
    /// `index` among those. Its word is looked for first while a popover may still be coming in.
    func option(_ word: String, of choice: String, at index: Int) -> XCUIElement {
        let own = button(word)
        return own.waitForExistence(timeout: 2) ? own : app.buttons.matching(NSPredicate(format: "label == %@", choice)).element(boundBy: index)
    }

    /// More in the bar, on the score and on a PDF (the roll drawer's own More is `ml-screens-roll-more`, the pill's
    /// «⋯» while it has no room `ml-pill-more`).
    var more: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == 'Ещё' AND NOT (identifier IN %@)", ["ml-screens-roll-more", "ml-pill-more"])).firstMatch
    }

    /// The piano roll in the pill: on it while it has room, else in its «⋯» (finding 22), which this opens.
    func pillRoll() -> XCUIElement {
        let roll = button("Ролл")
        let more = button(id: "ml-pill-more")
        if !roll.exists && more.exists {
            more.tap()
        }
        return roll
    }

    /// The piece's title in the bar, which opens the Contents (since v1.11 the bar's one way to them).
    var title: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label ENDSWITH 'открыть оглавление'")).firstMatch
    }

    // MARK: - The bar (v1.11, plan item 1: one mode button, «Вид», Sources in More)

    /// The mode in the bar (ModeButton): «Режим», the chosen mode its value, the modes in its menu.
    var modeButton: XCUIElement { button(id: "ml-bar-mode") }

    /// «Вид» in the bar (ViewButton): «Вид страницы» and, on the notes, the extra information and the player's layers.
    var viewButton: XCUIElement { button(id: "ml-bar-view") }

    /// A mode chosen as a player chooses it: the bar's mode button, then the mode's row in its menu (`navigate`, `select`,
    /// `pen`, as the probe names them), by the row's own id `ml-mode-<mode>`, so never the unseen H/S/P key of the same
    /// word; the row closes the menu.
    func chooseMode(_ mode: String) throws {
        try press(modeButton, "the mode in the bar")
        let row = button(id: "ml-mode-\(mode)")
        try pressRow(row, "\(mode) in the mode's menu")
        try gone(row, "the mode's menu after \(mode)")
    }

    /// «Вид» opened from the bar, with «Вид страницы»'s part at its top.
    func openView() throws {
        try press(viewButton, "«Вид» in the bar")
        try need(app.staticTexts["Вид страницы"], "«Вид страницы» in «Вид»")
    }

    /// Sources opened from More in the bar (the notes, the PDF and the recording alike): its sheet.
    func openSources(_ view: String) throws {
        try press(more, "More in the bar \(view)")
        try pressRow(button("Источники"), "Sources in More \(view)")
        try need(button("Закрыть другие версии"), "the Sources sheet \(view)")
    }

    /// Whether More in the bar offers Sources (not on a view shown over the piece): More opened, looked in and closed.
    func sourcesInMore(_ view: String) throws -> Bool {
        try press(more, "More in the bar \(view)")
        try need(button("Все настройки"), "More open \(view)")
        let there = button("Источники").exists
        try dismissPopover()
        return there
    }

    /// The control is there within `timeout`, or the journey stops here. A control a step has just shown is there at
    /// once: the short default makes a miss cost seconds, not tens; a step that waits on work passes its own.
    @discardableResult
    func need(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 4) throws -> XCUIElement {
        guard element.waitForExistence(timeout: timeout) else { throw miss("\(what) is not there") }
        return element
    }

    /// The control is there and takes a press, which it gets where it stands.
    func press(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 4) throws {
        try settled(element, what, timeout: timeout)
        element.tap()
        pause(0.5)
    }

    /// The control is there, takes a press, and stands still: its middle in the same place, within a few points, at two
    /// looks a quarter of a second apart, so a control on a sheet, a palette, a drawer or a popover still moving in is not
    /// pressed or measured on its way (a label that changes, as the pill's place while it plays, may shift it a little),
    /// within `standing` seconds of being there; a look then that found it pressable gets the next, as late as twice that.
    /// Its frame then.
    @discardableResult
    func settled(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 4, standing: TimeInterval = 3) throws -> CGRect {
        try need(element, what, timeout: timeout)
        let window = app.windows.firstMatch.frame
        let start = Date()
        var last: CGPoint?
        repeat {
            // One snapshot says whether it is there and where, where `exists` and two `frame`s took a query of the tree
            // each: with Insights or a popover open a query took about 0.7 s (run 47931147621), so a look of five queries
            // took 3 s and the look that finds it standing still never came. isHittable fails the whole test, not this
            // step, for an element with no point on the screen (a control still under a sheet that is going): asked only
            // once its frame meets the window.
            if let frame = try? element.snapshot().frame, window.intersects(frame), element.isHittable {
                let middle = CGPoint(x: frame.midX, y: frame.midY)
                if let before = last, abs(before.x - middle.x) <= 4, abs(before.y - middle.y) <= 4 { return frame }
                last = middle
            } else {
                last = nil
            }
            pause(0.25)
        } while Date().timeIntervalSince(start) < standing || (last != nil && Date().timeIntervalSince(start) < 2 * standing)
        throw miss("\(what) is there but cannot be pressed where it stands")
    }

    /// A row of an open popover (the mode's menu, «Инструмент», More) pressed where it stands. The screens run
    /// 47553676545 found the mode's rows and «Фортепиано» in «Инструмент» there, in the popover's own tree, shown whole and
    /// uncovered in its pictures, and XCTest did not call them hittable within `settled`'s 3 s in any appearance; the
    /// dark landscape's More was still fading in. So a row gets longer to stand still, and one that XCTest still does not
    /// call hittable while its popover is open, and whose middle is in the window, is tapped at its middle, as a finger
    /// would, with a SCREEN-TAP line in the log. What the press does is the journey's to check, as after any press.
    func pressRow(_ element: XCUIElement, _ what: String) throws {
        try need(element, what)
        if (try? settled(element, what, standing: 8)) != nil {
            element.tap()
            pause(0.5)
            return
        }
        let frame = element.frame
        let window = app.windows.firstMatch.frame
        guard element.exists, app.otherElements["PopoverDismissRegion"].exists, !frame.isEmpty,
              window.contains(CGPoint(x: frame.midX, y: frame.midY)) else {
            throw miss("\(what) is there but cannot be pressed where it stands")
        }
        print("SCREEN-TAP \(tag): \(what) not called hittable by XCTest; tapped at its middle \(Int(frame.midX)), \(Int(frame.midY))")
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        pause(0.5)
    }

    /// A control that shows itself chosen (a tool in the pen's palette, a view in the bar's switch) pressed, and chosen
    /// within `timeout` once it is.
    func choose(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 3) throws {
        try press(element, what)
        let start = Date()
        while !element.isSelected {
            guard Date().timeIntervalSince(start) < timeout else { throw miss("\(what) is not shown chosen after its press") }
            pause(0.25)
        }
    }

    /// The control has gone within `timeout`, or the journey stops here.
    func gone(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 5) throws {
        let start = Date()
        while element.exists {
            guard Date().timeIntervalSince(start) < timeout else { throw miss("\(what) is still there") }
            pause(0.25)
        }
    }

    /// Where a tap outside a popover lands, as shares of the window: on the top strip's row between the title and the mode
    /// button, where nothing stands in either orientation (SCREEN-BAR: the title from 126, the mode from 565 in portrait
    /// and 909 in landscape), above every popover the bar opens and away from the shelf's.
    static let outsidePopover = CGVector(dx: 0.48, dy: 0.045)

    /// A popover closes on a tap outside it, and has gone before the next step. Not a tap on the dismiss region, which
    /// XCTest makes at the middle of the region's first part: in run 47931147621 that lay on the notes beside a tall
    /// popover («Вид» in portrait, «Инструмент» in landscape), the tap moved the playhead or selected a bar there, and the
    /// popover stayed; nor the window's bottom left corner, the shelf's Undo.
    func dismissPopover() throws {
        app.windows.firstMatch.coordinate(withNormalizedOffset: Self.outsidePopover).tap()
        try gone(app.otherElements["PopoverDismissRegion"], "the popover after a tap outside it")
    }

    /// A finger held on `element` `inset` points in from its top right corner for `seconds`, then lifted (concert mode's
    /// way out, ConcertCover: the corner held until its circle has filled).
    func holdCorner(of element: XCUIElement, inset: CGFloat = 24, for seconds: TimeInterval) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0)).withOffset(CGVector(dx: -inset, dy: inset)).press(forDuration: seconds)
        pause(0.5)
    }

    /// A stroke of one finger across the window, between two places given as shares of its width and height.
    func stroke(from: CGVector, to: CGVector) {
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: from).press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: to))
        pause(0.5)
    }

    func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    // MARK: - Steps on the score

    /// The row a drag in Select runs along, on the first page in both orientations. Whichever staff it crosses, it selects
    /// its bars on both staves (1.7.1, «Всегда оба стана»).
    static let selectRow: CGFloat = 0.40
    /// Where a drag along that row starts and ends, as shares of the window's width: two places apart from each other,
    /// so that one drag starts outside the selection the other made (SEL-02: a press inside would extend it).
    static let selectPlaces: [(CGFloat, CGFloat)] = [(0.12, 0.22), (0.30, 0.40)]

    /// A new selection, made as a player makes one: a drag in Select (the mode chosen first if it is not), starting
    /// outside the selection there is, so it replaces it (SEL-03). The probe once the new selection shows.
    @discardableResult
    func choosePhrase() throws -> Probe {
        if probe()?["mode"] != "select" {
            try chooseMode("select")
            try until("Select chosen") { $0["mode"] == "select" }
        }
        let before = probe()?["sel"]
        let (from, to) = Self.selectPlaces[drags % Self.selectPlaces.count]
        drags += 1
        stroke(from: CGVector(dx: from, dy: Self.selectRow), to: CGVector(dx: to, dy: Self.selectRow))
        return try until("a new selection made by a drag in Select") { $0.span("sel") != nil && $0["sel"] != before }
    }

    /// A phrase selected whole, both hands, by a tap on its number on the score (the phrases spec, PHR-01; ScorePhraseMarks):
    /// its selectable span in place of the selection there was. The probe once the new selection shows.
    @discardableResult
    func pickPhrase(_ number: Int) throws -> Probe {
        let before = probe()?["sel"]
        try press(button(beginning: "Фраза \(number),"), "phrase \(number)'s number on the score")
        return try until("phrase \(number) selected by its number") { $0.span("sel") != nil && $0["sel"] != before }
    }

    func clearSelection() throws {
        try press(button("Снять выделение"), "Clear selection")
        try until("no selection after Clear selection") { $0["sel"] == "none" }
    }

    /// The pill's Play pressed with the sound loaded: the probe once the playing has moved on. With Цикл on the playing
    /// loops the selection, so its tick can wrap back to the loop's start between two reads: any other tick shows it moving.
    @discardableResult
    func play(_ what: String) throws -> Probe {
        try until("the sound loaded", timeout: 30) { $0.on("sound") }
        try press(button(beginning: "Играть с"), "the pill's Play \(what)")
        let first = try until("playing after Play \(what)") { $0.playing }
        return try until("the playing moving on \(what)") { $0.playing && $0.tick >= 0 && $0.tick != first.tick }
    }

    func stop() throws {
        try press(button(beginning: "Пауза ·"), "the pill's Pause")
        try until("stopped after Pause") { !$0.playing }
    }

    // MARK: - Pictures

    /// The screen as it is now, for the mockups, once it has settled for `settle` seconds: attached to the test and
    /// written to SCREENS_DIR, only when the pictures are asked for.
    func shot(_ name: String, settle: TimeInterval = 0.6) {
        guard pictures else { return }
        pause(settle)
        take(name)
    }

    private func take(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(name)-\(tag)"
        attachment.lifetime = .keepAlways
        test.add(attachment)
        if let folder = ProcessInfo.processInfo.environment["SCREENS_DIR"], !folder.isEmpty {
            let url = URL(fileURLWithPath: folder).appendingPathComponent("\(name)-\(tag).png")
            do { try upright(screenshot.image).write(to: url) } catch { print("SCREEN-WRITE \(url.path): \(error)") }
        }
        print("SCREEN \(name)-\(tag)")
    }

    /// The screen comes in the device's portrait pixels; in landscape (left) it is turned so the picture reads upright.
    private func upright(_ image: UIImage) -> Data {
        guard tag.hasPrefix("land"), let cg = image.cgImage else { return image.pngData() ?? Data() }
        let turned = UIImage(cgImage: cg, scale: 1, orientation: .left)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: turned.size, format: format).pngData { _ in turned.draw(at: .zero) }
    }

    /// What the screen showed when a journey failed: its picture and the buttons there (one snapshot of the screen; an
    /// open popover's alone, as XCTest then sees only it), each with its id where it has one, for the log.
    func failed(_ journey: String) {
        take("fail-\(journey)")
        var labels: [String] = []
        func visit(_ node: XCUIElementSnapshot) {
            if node.elementType == .button, !node.label.isEmpty, labels.count < 120 {
                labels.append(node.identifier.isEmpty ? node.label : "\(node.label) [\(node.identifier)]")
            }
            node.children.forEach(visit)
        }
        if let screen = try? app.snapshot() { visit(screen) }
        print("SCREEN-BUTTONS \(tag) \(journey): \(labels.joined(separator: " | "))")
    }
}

/// The bottom shelf (v1.11 bottom-shelf): the selection's actions, which stand on it by their words while it has room.
extension Walk {
    /// «Тональность» on the shelf (v1.13, `KeyButton`), by its id while it stands there.
    var shelfKey: XCUIElement { button(id: "ml-shelf-key") }

    /// «Тональность» opened from the shelf: its button while the shelf has room for it, else its item in the shelf's «⋯»
    /// (E-key-18), named whole («Тональность: …»); its popover's «На полтона выше» shown.
    func openKey(_ what: String) throws {
        if shelfKey.exists {
            try press(shelfKey, "«Тональность» on the shelf \(what)")
        } else {
            try press(button(id: "ml-pill-more"), "the shelf's «⋯», for «Тональность» \(what)")
            try pressRow(button(beginning: "Тональность"), "«Тональность» in the shelf's «⋯» \(what)")
        }
        try need(button("На полтона выше"), "«Тональность»'s popover \(what)")
    }

    /// «Ещё…» of the selection's actions on the shelf.
    var selectionMore: XCUIElement { button(id: "ml-selection-more") }

    /// A selection's action by its word (Фокус, Черновик, Аппликатура, Инсайты, Заметка, Закладка, Спросить): on the shelf
    /// while it has room, else in the selection's «Ещё…», which this opens (E-shelf-2).
    func selectionAction(_ word: String) throws -> XCUIElement {
        let action = button(word)
        if !action.exists {
            try press(selectionMore, "the selection's «Ещё…» on the shelf, for «\(word)»")
        }
        return action
    }
}
