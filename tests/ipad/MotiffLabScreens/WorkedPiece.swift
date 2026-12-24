import UIKit
import XCTest

/// The screens' two appearances the journeys of a piece worked at are taken in: light in landscape, which also asserts
/// in the walk without pictures, and dark in portrait, only when the pictures are asked for (SCREENS_DIR); and light in
/// portrait where the screen differs in kind, or in half the screen beside another app.
@MainActor
enum ScreensLook {
    case light, dark, lightPortrait, half

    /// The screen stands as on the whole iPad in landscape: one row of the shelf, its panels beside the notes.
    var wide: Bool { self == .light }
    var landscape: Bool { self == .light || self == .half }
    /// What the launch says of it: half of an 11-inch iPad's screen in landscape.
    var arguments: [String] { self == .half ? WindowPart.arguments(590, 820) : [] }
    /// The end of each picture's name.
    var tag: String {
        switch self {
        case .light: "land"
        case .dark: "port-dark"
        case .lightPortrait: "port"
        case .half: "half"
        }
    }
}

/// «К Элизе» as its musician left it (`-ml-screens-worked`, WorkedPieceSeed): five own phrases, the third in two parts,
/// the first and the fourth with names. The steps the journeys share, each as a musician does it: the arrows go by the
/// phrases, a tool is opened from «Инструменты», a bar of the sheet is touched where it is drawn.
@MainActor
struct WorkedPiece {
    /// Where the phrases and the parts lie, in ticks, as the probe says the place.
    static let theme = 0..<2880
    static let second = 2880..<5760
    static let third = 5760..<10560
    static let thirdFirstPart = 5760..<7920
    static let thirdSecondPart = 7920..<10560
    static let themeAgain = 10560..<13440

    let walk: Walk
    let look: ScreensLook

    /// A journey that starts with the piece open on its notes, the iPad turned as `look` has it; a step that does not
    /// hold leaves its picture and ends it.
    static func journey(_ name: String, _ look: ScreensLook, of test: XCTestCase, _ arguments: [String] = [],
                        _ body: (WorkedPiece) throws -> Void) throws {
        try launched(name, look, of: test, ["-ml-screens-worked"] + arguments) { walk in
            try walk.openNotes("К Элизе")
            try soundReady(walk)
            try body(WorkedPiece(walk: walk, look: look))
        }
    }

    /// A journey on the example piece just opened from an empty library in landscape: no place and no phrases, its sound
    /// ready.
    static func untouched(_ name: String, of test: XCTestCase, _ body: (Walk) throws -> Void) throws {
        try launched(name, .light, of: test) { walk in
            try walk.openFurElise()
            try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
            try soundReady(walk)
            try body(walk)
        }
    }

    /// The open piece's sound loaded: until then «Повтор» takes no touch and the trace has no bars to lie under.
    static func soundReady(_ walk: Walk) throws {
        let play = try walk.need(walk.button("Слушать пьесу"), "Play with no place", timeout: 30)
        try walk.see("the sound ready", timeout: 30) { play.isEnabled }
    }

    /// The app launched on a library cleared by the walk, with the sheet's elements to touch it by (`-ml-screens-spoken`).
    static func launched(_ name: String, _ look: ScreensLook, of test: XCTestCase, _ arguments: [String] = [],
                         _ body: (Walk) throws -> Void) throws {
        if look != .light { try Walk.picturesAsked() }
        XCUIDevice.shared.orientation = look.landscape ? .landscapeLeft : .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: look.tag, dark: look == .dark, test: test)
        walk.launch(["-ml-screens-reset", "-ml-screens-spoken"] + look.arguments + arguments)
        defer { walk.app.terminate() }
        do {
            try turned(walk, look)
            try body(walk)
        } catch {
            walk.failed(name)
            throw error
        }
    }

    /// The app fills the screen as the iPad is held: it may still be turning as its launch ends, and a touch goes by place
    /// (run 51657650050: «Ещё» touched 175 pt off). In half the screen its window is not the screen's.
    private static func turned(_ walk: Walk, _ look: ScreensLook) throws {
        guard look != .half else { return }
        try walk.see("the app turned as the iPad is held", timeout: 10) {
            let window = walk.app.windows.firstMatch.frame
            return window.origin == .zero && (window.width > window.height) == look.landscape
        }
    }

    // MARK: - The place

    /// The arrow to the phrase (or part) after, and to the one before: `place` is chosen.
    func next(_ place: Range<Int>) throws {
        try walk.press(walk.button("Следующая фраза"), "the arrow to the next phrase")
        try chosen(place)
    }

    func previous(_ place: Range<Int>) throws {
        try walk.press(walk.button("Предыдущая фраза"), "the arrow to the phrase before")
        try chosen(place)
    }

    func chosen(_ place: Range<Int>) throws {
        try walk.until("the place \(place)") { $0.span("sel") == place }
    }

    /// The first phrase, «тема», chosen by the arrows: from the piece's start the next one is the second.
    func chooseTheme() throws {
        try next(Self.second)
        try previous(Self.theme)
    }

    /// The third phrase, chosen by the arrows from the piece's start.
    func chooseThird() throws {
        try next(Self.second)
        try next(Self.third)
    }

    /// Where bar `number` is drawn, `x` of its width from its start: a finger's place on the sheet.
    static func spot(of number: Int, at x: CGFloat, _ walk: Walk) throws -> XCUICoordinate {
        let bar = try walk.settled(walk.element("такт \(number)"), "bar \(number) on the sheet", timeout: 10).frame
        return walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: bar.minX + bar.width * x, dy: bar.midY))
    }

    // MARK: - The panels

    /// Bar `number`, and so its system's staves, stands whole in the notes' room above the panel open from the bottom: a
    /// panel moves the notes up and covers none of the place (kit rules, «Книжная ориентация»; run 51501117254 in half the
    /// screen). The panel's edge is its host's: the ids of what it holds begin under its header.
    static func wholeAboveThePanel(bar number: Int, _ walk: Walk) throws {
        let bar = walk.element("такт \(number)"), notes = walk.element(id: "ml-notes"), panel = walk.element(id: "ml-panel")
        try walk.see("bar \(number) whole above the panel") {
            guard bar.exists else { return false }
            let frame = bar.frame
            return frame.minY >= notes.frame.minY && frame.maxY <= panel.frame.minY
        }
    }

    /// «Инструменты» open; in portrait raised by «Выше или ниже», so that its rows show.
    func tools() throws {
        try walk.press(walk.element(id: "ml-tools"), "«Инструменты»")
        try walk.need(walk.element(id: "ml-tools-panel"), "the tools")
        try raise()
    }

    /// A tool opened from «Инструменты» by the name of its row.
    func tool(_ name: String) throws {
        try tools()
        try pressInPanel(name)
    }

    /// The open panel at its high height in portrait, once: the screen keeps it.
    func raise(_ id: String = "ml-panel") throws {
        guard !look.wide else { return }
        let panel = walk.element(id: id)
        let low = try walk.settled(panel, "the panel").frame
        guard low.height < walk.app.frame.height / 2 else { return }
        try walk.press(walk.button(beginning: "Панель выше или ниже"), "«Выше или ниже»")
        try walk.settled(panel, "the panel at its other height")
    }

    /// A button of the open panel, by the start of its name; the sheet has its phrases' buttons by the same names.
    func inPanel(_ name: String) -> XCUIElement {
        walk.element(id: "ml-panel").buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    func pressInPanel(_ name: String) throws {
        try Self.show(inPanel(name), walk)
        try walk.press(inPanel(name), "«\(name)» in the panel")
    }

    /// A switch of the open panel turned, once it can be; it then reads `on`.
    func turn(_ name: String, on: Bool) throws {
        let control = walk.element(id: "ml-panel").switches[name]
        try Self.show(control, walk)
        try walk.see("«\(name)» can be turned", timeout: 30) { control.isEnabled }
        try walk.press(control, "«\(name)»")
        try walk.see("«\(name)» \(on ? "on" : "off")") { control.value as? String == (on ? "1" : "0") }
    }

    /// What the panel scrolls, moved until `control` is in view: a touch goes by place, and past the panel's edge it
    /// would be the shelf's. A list makes its lower rows only as they come into view.
    static func show(_ control: XCUIElement, _ walk: Walk) throws {
        let list = try walk.need(walk.element(id: "ml-panel").scrollViews.firstMatch, "what the open panel holds")
        for _ in 1...5 {
            guard control.exists else {
                list.swipeUp(velocity: .slow)
                continue
            }
            let frame = control.frame, view = list.frame
            if frame.maxY > view.maxY {
                list.swipeUp(velocity: .slow)
            } else if frame.minY < view.minY {
                list.swipeDown(velocity: .slow)
            } else {
                return
            }
        }
    }

    func closePanel(_ id: String = "ml-panel") throws {
        try walk.press(walk.button("Закрыть панель"), "the panel's close")
        try walk.see("the panel gone") { !walk.element(id: id).exists }
    }

    // MARK: - The library

    /// A section of the library, by the start of its name; in portrait they wait behind «Разделы».
    func section(_ name: String) throws {
        if !look.wide { try walk.press(walk.button("Разделы"), "«Разделы»", timeout: 10) }
        try walk.press(walk.button(beginning: name), "«\(name)» of the library", timeout: 10)
    }

    // MARK: - The sound

    func play() throws {
        try walk.press(walk.button("Слушать место"), "Play of the place", timeout: 30)
        try walk.until("the place sounds", timeout: 10) { $0.on("playing") }
    }

    func pause() throws {
        try walk.press(walk.button("Пауза"), "Pause")
        try walk.until("the sound paused") { !$0.on("playing") }
    }
}
