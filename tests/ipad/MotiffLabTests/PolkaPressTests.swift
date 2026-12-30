import Combine
import SwiftUI
import XCTest

@testable import MotiffLab

/// Whose a touch beside a button is, and how long a press holds (PolkaPress; kit rules, «Зоны касания и жесты»; IN-01).
@MainActor
final class PolkaPressTests: XCTestCase {
    private let button = CGRect(x: 100, y: 100, width: 64, height: 64)

    private func reach(beside others: CGRect...) -> EdgeInsets {
        PolkaCatchField.reach(of: button, among: others)
    }

    /// Alone in its bar a button takes a touch as far as the kit says, on every side.
    func testAButtonAloneTakesWhatIsNearIt() {
        let most = PolkaBehavior.touchCatch
        XCTAssertEqual(reach(), EdgeInsets(top: most, leading: most, bottom: most, trailing: most))
        XCTAssertEqual(reach(beside: button.offsetBy(dx: 200, dy: 0)), reach(), "the next one far away")
    }

    /// Between two buttons the border is in the middle, so nothing between them is lost or taken twice.
    func testBetweenTwoTheBorderIsInTheMiddle() {
        let next = button.offsetBy(dx: 70, dy: 0)
        XCTAssertEqual(reach(beside: next).trailing, 3)
        XCTAssertEqual(PolkaCatchField.reach(of: next, among: [button]).leading, 3)
        XCTAssertEqual(reach(beside: next).leading, PolkaBehavior.touchCatch)
        XCTAssertEqual(reach(beside: button.offsetBy(dx: 64, dy: 0)).trailing, 0, "touching, each its own")
        XCTAssertEqual(reach(beside: button.offsetBy(dx: 0, dy: -72)).top, 4, "a row over it")
        XCTAssertEqual(reach(beside: button.offsetBy(dx: 0, dy: 72)).bottom, 4, "a row under it")
        XCTAssertEqual(reach(beside: button.insetBy(dx: 8, dy: 8)), reach(), "one laid over it")
    }

    /// The press holds up to forty points from the button's edge, on any side.
    func testThePressHoldsUntilTheFingerIsFarFromTheEdge() {
        let far = PolkaBehavior.touchHold
        XCTAssertTrue(holds(CGPoint(x: button.midX, y: button.midY)))
        XCTAssertTrue(holds(CGPoint(x: button.maxX + far, y: button.midY)))
        XCTAssertFalse(holds(CGPoint(x: button.maxX + far + 1, y: button.midY)))
        XCTAssertFalse(holds(CGPoint(x: button.minX - far, y: button.minY - far)), "past the corner")
        XCTAssertTrue(holds(CGPoint(x: button.midX, y: button.maxY), from: CGPoint(x: button.midX, y: button.maxY + 10)), "come down beside it")
    }

    /// The stylus' and a pointer's point is exact: they press a button only on it, from the coming down to the lift.
    func testOnlyAFingerPressesFromBesideAButton() {
        let middle = CGPoint(x: button.midX, y: button.midY), beside = CGPoint(x: button.midX, y: button.maxY + 5)
        XCTAssertTrue(holds(middle, finger: false))
        XCTAssertFalse(holds(beside, finger: false), "slid off")
        XCTAssertFalse(holds(middle, from: beside, finger: false), "slid on")
        XCTAssertFalse(holds(beside, from: beside, finger: false))
        let field = PolkaCatchField()
        XCTAssertTrue(field.finger)
        field.began(.pencil)
        XCTAssertFalse(field.finger)
        field.began(.indirectPointer)
        XCTAssertFalse(field.finger)
        field.began(.direct)
        XCTAssertTrue(field.finger)
    }

    /// E-stylus-39: the stylus beside a button writes only where the button's bar lies over the notes, never beside a window's.
    func testATouchBesideAButtonIsTheNotesOnlyByABarOverThem() {
        var told = 0
        let watch = PolkaCatchField.missed.sink { told += 1 }
        defer { watch.cancel() }
        let on = CGPoint(x: button.midX, y: button.midY), beside = CGPoint(x: button.midX, y: button.maxY + 5)
        let window = PolkaCatchField(), bar = PolkaCatchField(overNotes: true)
        window.began(.pencil)
        window.came(down: beside, button)
        bar.came(down: beside, button)
        XCTAssertEqual(told, 0, "a window's button, and a finger beside the bar's")
        bar.began(.pencil)
        bar.came(down: on, button)
        XCTAssertEqual(told, 0, "on the button")
        bar.came(down: beside, button)
        XCTAssertEqual(told, 1)
    }

    private func holds(_ place: CGPoint, from start: CGPoint? = nil, finger: Bool = true) -> Bool {
        PolkaCatchField.holds(place, from: start ?? CGPoint(x: button.midX, y: button.midY), button, finger: finger)
    }

    /// The line, 32 high, takes a touch 12 over it and none under it, where the shelf is.
    func testTheLineTakesATouchOverIt() {
        let line = CGRect(x: 0, y: 700, width: 1000, height: PolkaSize.stripRest)
        let taken = PolkaReach(by: .line).path(in: line).boundingRect
        XCTAssertEqual(taken.minY, line.minY - PolkaBehavior.lineCatch)
        XCTAssertEqual(taken.maxY, line.maxY)
        XCTAssertGreaterThanOrEqual(taken.height, PolkaSize.touchMin)
    }

    /// A button in a bar is as large as out of one, whatever it takes beside it.
    func testABarChangesNoButtonsSize() {
        func shelf() -> some View {
            PolkaShelfIconButton(icon: .play, title: "") {}
        }
        XCTAssertEqual(OfferedSize.of(shelf().polkaCatches(), width: nil, at: .large), OfferedSize.of(shelf(), width: nil, at: .large))
    }
}
