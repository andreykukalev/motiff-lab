import UIKit
import XCTest

/// Throwaway, for the repeat of 1.26: whether the first touch of the speed's number after a piece is opened opens its
/// popover (the speed test missed one of its presses in each orientation, run 51501179014). What stood under the finger
/// is printed when it does not.
@MainActor
final class FirstTouchUITests: XCTestCase {
    func testTheFirstTouchOfTheSpeed() throws { try touches(.landscapeLeft) }
    func testTheFirstTouchOfTheSpeedInPortrait() throws { try touches(.portrait) }

    private func touches(_ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        var lost: [String] = []
        // A finger at the number as soon as it takes touches, the same by XCTest's own tap as the speed test does, and a
        // finger two seconds after.
        for (round, how) in ["at once", "at once", "at once", "by its element", "by its element", "after 2 s", "after 2 s"].enumerated() {
            let name = "\(orientation == .portrait ? "port" : "land") \(round + 1) \(how)"
            let walk = Walk(tag: "first-touch-\(orientation == .portrait ? "port" : "land")", dark: false, test: self)
            walk.launch(["-ml-screens-reset"])
            defer { walk.app.terminate() }
            try walk.openFurElise()
            try walk.until("the notes ready", timeout: 30) { $0.screen == "score" && $0.ready }
            let speed = walk.tempo(), ramp = walk.element("Ускорять по кругу")
            let frame = try walk.need(speed, "the speed", timeout: 30).frame
            let play = walk.button("Слушать пьесу")
            let start = Date()
            while !play.isEnabled, Date().timeIntervalSince(start) < 60 { walk.pause(0.05) }
            print("FIRST-TOUCH \(name): sound after \(Date().timeIntervalSince(start)) s, frame \(frame) then \(speed.frame), enabled \(speed.isEnabled)")
            if how == "after 2 s" { walk.pause(2) }
            if how == "by its element" {
                speed.tap()
            } else {
                walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
            }
            let opened = ramp.waitForExistence(timeout: 3)
            print("FIRST-TOUCH \(name): \(opened ? "OPENED" : "LOST") · \(walk.probe()?.line ?? "no probe")")
            guard !opened else { continue }
            lost.append(name)
            print("FIRST-TOUCH \(name) under the finger: \(walk.standing(at: CGPoint(x: frame.midX, y: frame.midY)).joined(separator: " | "))")
            print("FIRST-TOUCH \(name) buttons: \(walk.buttonsShown().joined(separator: " | "))")
            walk.shot("first-touch-\(round + 1)", settle: 0)
            walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
            print("FIRST-TOUCH \(name) second touch: \(ramp.waitForExistence(timeout: 3) ? "OPENED" : "LOST")")
        }
        XCTAssertEqual(lost, [], "the first touch of the speed opened nothing")
    }
}
