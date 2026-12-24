import UIKit
import XCTest

/// A step of a journey that did not hold: the control or screen the walk expected, and the app's probe line then.
struct WalkMiss: Error, CustomStringConvertible {
    let what: String
    let probe: String?
    /// The buttons on the screen at the miss, by label, so a run's log says what stood there in place of what was missed.
    var buttons: [String] = []

    var description: String {
        what + (probe.map { " · probe: \($0)" } ?? "") + (buttons.isEmpty ? "" : " · buttons: " + buttons.joined(separator: " | "))
    }
}

/// The app's own state as its Debug probe says it (`ScreensProbe.line()`, read from the element `ml-screens-probe`):
/// `screen=score ready=1 piece=3 … sel=480-2400 range=480-2400 focus=0 …`.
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
}

/// The app as the walk drives it (the «Полка» UI tests): launched in Russian in one appearance, the probe, and the steps
/// a test takes. A step that does not find what it expects throws `WalkMiss`.
@MainActor
final class Walk {
    let tag: String
    private let theme: String
    private unowned let test: XCTestCase
    private(set) var app = XCUIApplication()
    /// Whether the pictures for the mockups are asked for (SCREENS_DIR): without them a journey takes none and waits for
    /// nothing to settle.
    let pictures = Walk.picturesWanted

    nonisolated private static var picturesWanted: Bool { !(ProcessInfo.processInfo.environment["SCREENS_DIR"] ?? "").isEmpty }

    /// A journey only for the pictures (portrait, the dark theme): skipped when they are not asked for, as the walk without
    /// pictures asserts in one appearance.
    static func picturesAsked() throws {
        guard picturesWanted else {
            throw XCTSkip("portrait and the dark theme are pictured when the pictures are asked for (SCREENS_DIR)")
        }
    }

    init(tag: String, dark: Bool, test: XCTestCase) {
        self.tag = tag
        theme = dark ? "night" : "daylight"
        self.test = test
    }

    // MARK: - Launching

    /// The half page ahead as a launch's arguments say it (`PageViewSettings.aheadKey`).
    static let halfAhead = "-motiff.pageView.halfAhead"

    /// The observation at a piece's first opening turned off, as a launch's arguments say it (`PolkaObservationSwitch.offKey`).
    static let noObservation = "-motiff.hint.beginning.off"

    /// The app launched again with `arguments`, in Russian unless they name a language, and the walk's appearance. «Вид страницы»'s turning, sizes and
    /// half page ahead (PageViewSettings) and «Отсчёт» (CountInSwitch), which a test changes and the iPad keeps, are read as
    /// their defaults at every launch (the launch's arguments come before what is kept), the half page unless `arguments`
    /// say it themselves. The observation at a piece's first opening (PolkaObservationSwitch) shows only where `arguments`
    /// ask for it, so every other journey sees the strip's line as it always did.
    func launch(_ arguments: [String]) {
        app.terminate()
        app = XCUIApplication()
        let observation = arguments.contains(Self.noObservation) ? [] : [Self.noObservation, "<true/>"]
        let half = arguments.contains(Self.halfAhead) ? [] : [Self.halfAhead, "<false/>"]
        let language = arguments.contains("-AppleLanguages") ? [] : ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launchArguments = language + ["-motiff.settings", "{\"appearance.theme\" = \"\(theme)\";}",
                               "-motiff.pageView.turning", "pages", "-motiff.polka.pageSize.portrait", "width",
                               "-motiff.polka.pageSize.landscape", "two", "-motiff.countIn", "<false/>", "-ml-screens"] + half + observation + arguments
        app.launch()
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

    /// Waits until `holds` (a look at the screen, not the probe); a miss naming `what` when it does not within `timeout`.
    func see(_ what: String, timeout: TimeInterval = 5, _ holds: () -> Bool) throws {
        let start = Date()
        repeat {
            if holds() { return }
            pause(0.25)
        } while Date().timeIntervalSince(start) < timeout
        throw miss("\(what): not so after \(Int(timeout)) s")
    }

    func miss(_ what: String) -> WalkMiss {
        WalkMiss(what: what, probe: probe()?.line, buttons: buttonsShown())
    }

    /// The labels of the buttons on the screen, from one snapshot of the tree (at most 60).
    func buttonsShown() -> [String] {
        guard let root = try? app.snapshot() else {
            // No snapshot (a menu up may refuse one): the buttons one query at a time, said as unsnapped.
            return ["(no snapshot)"] + app.buttons.allElementsBoundByIndex.prefix(60).map(\.label).filter { !$0.isEmpty }
        }
        var labels: [String] = []
        var left: [XCUIElementSnapshot] = [root]
        while let next = left.popLast(), labels.count < 60 {
            if next.elementType == .button, !next.label.isEmpty { labels.append(next.label) }
            left.append(contentsOf: next.children.reversed())
        }
        return labels
    }

    // MARK: - Controls

    func button(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    func button(beginning prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    /// Whether one of the buttons named `label` is chosen: at 100 % the shelf's number reads as the speed's preset does.
    func chosen(_ label: String) -> Bool {
        app.buttons.matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex.contains { $0.isSelected }
    }

    /// Any element by its label, whatever its kind (a waveform, a cover over the pages).
    func element(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    func element(beginning prefix: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    /// The shelf's tempo or speed, whose number at its middle opens the speed's popover (PolkaSpeedControl): one
    /// adjustable element for VoiceOver («Темп», «Открыть скорость» its named action, PolkaTempo), so no button of its own
    /// in the tree; its − at its left and + at its right step by 5 %.
    func tempo() -> XCUIElement {
        element("Темп")
    }

    /// Any element whose label holds `words` (a line of text with links, read whole).
    func said(_ words: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    /// The control is there within `timeout`, or the journey stops here. A control a step has just shown is there at
    /// once: the short default makes a miss cost seconds, not tens; a step that waits on work passes its own.
    @discardableResult
    func need(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 4) throws -> XCUIElement {
        guard element.waitForExistence(timeout: timeout) else { throw miss("\(what) is not there") }
        return element
    }

    /// The control is there and stands still on the screen, and gets a touch at its middle: by place, as a finger
    /// would, not through XCTest's own hit test, which answered for the wrong element (the search's whole text field over
    /// its «✕», #1028; a library row under a dialog's row, #1035; the system's number pad, #1031). Whether the touch did
    /// what it should, the journey's next step asks (the probe or what the screen shows). A switch on a card of a panel
    /// has the whole card as its frame (run 51363182264), so a switch is touched near the right end, where it is drawn.
    func press(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 4) throws {
        let control = try settled(element, what, timeout: timeout)
        let frame = control.frame
        let width = control.elementType == .switch ? min(frame.width, 80) : frame.width
        touch(CGRect(x: frame.maxX - width, y: frame.minY, width: width, height: frame.height))
        pause(0.5)
    }

    /// A finger's tap at the middle of `frame`.
    private func touch(_ frame: CGRect) {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
    }

    /// The control is there, its middle on the screen, and stands still: its middle in the same place, within a few
    /// points, at two looks a quarter of a second apart, so a control on a sheet, a palette, a drawer or a popover still
    /// moving in is not pressed or measured on its way (a label that changes, as the pill's place while it plays, may
    /// shift it a little), within `standing` seconds of being there; a look then that found it on the screen gets the
    /// next, as late as twice that. What the tree said of it then.
    @discardableResult
    func settled(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 4, standing: TimeInterval = 3) throws -> XCUIElementSnapshot {
        try need(element, what, timeout: timeout)
        let window = app.windows.firstMatch.frame
        let start = Date()
        var last: CGPoint?
        repeat {
            // One snapshot says whether it is there and where, where `exists` and two `frame`s took a query of the tree
            // each: with Insights or a popover open a query took about 0.7 s (run 47931147621), so a look of five queries
            // took 3 s and the look that finds it standing still never came. No isHittable: the press goes by place.
            if let seen = try? element.snapshot(), window.contains(CGPoint(x: seen.frame.midX, y: seen.frame.midY)) {
                let middle = CGPoint(x: seen.frame.midX, y: seen.frame.midY)
                if let before = last, abs(before.x - middle.x) <= 4, abs(before.y - middle.y) <= 4 { return seen }
                last = middle
            } else {
                last = nil
            }
            pause(0.25)
        } while Date().timeIntervalSince(start) < standing || (last != nil && Date().timeIntervalSince(start) < 2 * standing)
        throw miss("\(what) is there but not on the screen and still: \(unpressed(element, in: window, refused: last == nil))")
    }

    /// Why a control that is there got no press, for a miss: whether the last look found its middle off the screen
    /// (`refused`) or only moving, its frame and the window's, and what the tree holds at its middle (`standing`).
    private func unpressed(_ element: XCUIElement, in window: CGRect, refused: Bool) -> String {
        guard let frame = try? element.snapshot().frame else { return "no snapshot of it" }
        let middle = CGPoint(x: frame.midX, y: frame.midY)
        return (refused ? "its middle off the screen at the last look" : "did not stand still") + ", frame \(frame) in window \(window), at its middle "
            + standing(at: middle).joined(separator: " | ")
    }

    /// The innermost elements whose frame holds `point`, in the tree's order (the last lies over the others), each by its
    /// kind (`XCUIElement.ElementType`'s number: 1 other, 4 window, 9 button, 46 scroll view, 48 text, 49 field), label, id
    /// and frame, from one snapshot of the tree (at most 12).
    func standing(at point: CGPoint) -> [String] {
        guard let root = try? app.snapshot() else { return ["(no snapshot)"] }
        var found: [String] = []
        var left: [XCUIElementSnapshot] = [root]
        while let next = left.popLast(), found.count < 12 {
            if next.frame.contains(point), !next.children.contains(where: { $0.frame.contains(point) }) {
                found.append("kind \(next.elementType.rawValue) «\(next.label)» \(next.identifier) \(next.frame)")
            }
            left.append(contentsOf: next.children.reversed())
        }
        return found
    }

    func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    // MARK: - The places of «Полка»

    /// Für Elise opened from the empty library's first-launch page (B-99) on the piece screen, its notes there.
    func openFurElise() throws {
        try press(button(beginning: "Für Elise"), "Für Elise on the library's first-launch page", timeout: 20)
        try need(element(id: "ml-notes"), "the notes", timeout: 20)
    }

    /// The line of the piece `title` pressed in the library, which the walk's launch put there. Its line is found under
    /// «Все пьесы» when the library does not show it at once (behind «Разделы» in portrait).
    private func open(_ title: String) throws {
        let line = button(beginning: title)
        if !line.waitForExistence(timeout: 20) {
            let sections = button("Разделы")
            if sections.exists { try press(sections, "«Разделы»") }
            try press(button(beginning: "Все пьесы"), "«Все пьесы»")
        }
        try press(line, "«\(title)» in the library", timeout: 10)
    }

    /// The walk's recording (`-ml-screens-recording`: «Этюд на слух», a piece that is only its recording, RecordingSeed)
    /// opened from the library on the recording's screen, its sound ready for Play.
    func openRecording() throws {
        try open("Этюд на слух")
        try until("the recording's screen with its sound ready", timeout: 30) { $0.screen == "recording" && $0.ready }
    }

    /// A piece with notes that the walk's launch put in the library (`title`), opened from it on its notes, drawn.
    func openNotes(_ title: String) throws {
        try open(title)
        try need(element(id: "ml-notes"), "the notes", timeout: 30)
        try until("the notes drawn", timeout: 30) { $0.screen == "score" && $0.ready }
    }

    /// The walk's piece with notes and a recording (`-ml-screens-materials`: «Пьеса с записью», RecordingSeed) opened
    /// from the library on its notes; its recording is a row of «Ещё» there (the top bar names a source only while one
    /// that is not the main one is open, Andrei's answer 7 of 21.12).
    func openNotesWithRecording() throws {
        try openNotes("Пьеса с записью")
        try need(button("Ещё: о пьесе, источники нот, настройки"), "«Ещё», where the piece's sources are", timeout: 10)
    }

    /// A recording of the piece chosen among its sources in the notes' «Ещё», until its screen is there with its sound
    /// ready.
    func chooseRecording() throws {
        try press(button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
        try press(element(id: "ml-materials-recording"), "the recording among the sources in «Ещё»")
        try until("the recording's screen with its sound ready", timeout: 30) { $0.screen == "recording" && $0.ready }
    }

    /// The page turned by «Следующая страница» in the whole-piece strip (Andrei's answer 6 of 21.12). Whether the page
    /// turned, the next step asks.
    func turnPage() throws {
        try touchInStrip("Следующая страница")
    }

    /// A button of the open whole-piece strip, by the start of its name. The strip a touch opened closes by itself 3 s
    /// after the last touch (kit, `strip-closes`), less than `press` takes to see a control stand still, so the button
    /// is touched at the first look that finds it, and a strip gone before that look is touched open again. One open
    /// already may close at any moment, so its time is waited out first; one that stays is held open by the app and its
    /// button is touched as it stands. Whether the touch did what it should, the next step asks.
    func touchInStrip(_ name: String) throws {
        let wanted = button(beginning: name)
        let start = Date()
        while wanted.exists, Date().timeIntervalSince(start) < 4 { pause(0.25) }
        for _ in 1...3 {
            if !wanted.exists { touch(try settled(element(id: "ml-strip"), "the thin strip, which opens by a touch").frame) }
            // `exists` first: a snapshot of a button gone is asked for again and again for 3 s.
            guard wanted.exists, let frame = try? wanted.snapshot().frame else { continue }
            touch(frame)
            pause(0.5)
            return
        }
        throw miss("«\(name)» is not in the strip touched open three times")
    }

    /// «Вся запись» over the wave drawn close (B-146), not the whole recording's strip, a button of the same name
    /// while it is thin (R-01).
    func wholeRecording() -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Вся запись", "ml-strip")).firstMatch
    }

    /// The first row of the recording's wave, «Запись с 0:00 по …» (as long as the screen's shape makes a row).
    func waveRow() -> XCUIElement {
        said("Запись с 0:00 по")
    }

    /// The one row of the wave drawn close, «Запись с 0:10 по 0:30» (B-146).
    func closeRow() -> XCUIElement {
        said("Запись с ")
    }

    // MARK: - Pictures

    /// A tap away from an open popover, on the notes' paper, which closes it and does nothing else; at `place` of the
    /// app when the popover lies over the usual one.
    func outside(at place: CGVector = CGVector(dx: 0.2, dy: 0.6)) {
        WindowPart.spot(place, of: app).tap()
    }

    /// The screen as it is now, for the mockups, once it has settled for `settle` seconds: attached to the test and
    /// written to SCREENS_DIR, only when the pictures are asked for.
    func shot(_ name: String, settle: TimeInterval = 0.6) {
        guard pictures else { return }
        pause(settle)
        take(name)
    }

    private func take(_ name: String) {
        let window = app.windows.firstMatch.frame
        ScreenPicture(name: "\(name)-\(tag)", landscape: window.width > window.height).take(for: test)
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

