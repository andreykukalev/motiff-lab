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
    let pictures = !(ProcessInfo.processInfo.environment["SCREENS_DIR"] ?? "").isEmpty

    init(tag: String, dark: Bool, test: XCTestCase) {
        self.tag = tag
        theme = dark ? "night" : "daylight"
        self.test = test
    }

    // MARK: - Launching

    /// The app launched again with `arguments`, in Russian and the walk's appearance. «Вид страницы»'s turning and concert
    /// mode, which a test changes and the iPad keeps (PageViewSettings), are read as their defaults at every launch (the
    /// launch's arguments come before what is kept).
    func launch(_ arguments: [String]) {
        app.terminate()
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU", "-motiff.settings", "{\"appearance.theme\" = \"\(theme)\";}",
                               "-motiff.pageView.turning", "pages", "-motiff.pageView.concert", "NO", "-ml-screens"] + arguments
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

    func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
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
