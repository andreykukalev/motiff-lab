import SwiftUI
import XCTest

@testable import MotiffLab

/// A finger's touch in what scrolls that slipped or missed a little (PolkaListTouch; kit rules, «Зоны касания и жесты»; IN-01,
/// E-near-4).
@MainActor
final class PolkaListTouchTests: XCTestCase {
    private var window: UIWindow?
    private var pressed: [String] = []

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
    }

    /// Of two lying one over the other the smaller is touched, the bin on its card; under the finger none, nothing.
    func testWhatLiesUnderTheFinger() {
        let card = CGRect(x: 0, y: 0, width: 300, height: 100), bin = CGRect(x: 240, y: 20, width: 44, height: 44)
        XCTAssertEqual(PolkaListTouch.under(CGPoint(x: 250, y: 40), [card, bin]), 1)
        XCTAssertEqual(PolkaListTouch.under(CGPoint(x: 20, y: 40), [card, bin]), 0)
        XCTAssertNil(PolkaListTouch.under(CGPoint(x: 20, y: 110), [card, bin]))
    }

    /// Beside them the nearest is, no farther than the kit says; what is under the finger has its touch already.
    func testATouchBesideIsTheNearestsWithinReach() {
        let one = CGRect(x: 0, y: 0, width: 300, height: 48), two = CGRect(x: 0, y: 58, width: 300, height: 48)
        XCTAssertEqual(PolkaListTouch.beside(CGPoint(x: 20, y: 52), [one, two]), 0)
        XCTAssertEqual(PolkaListTouch.beside(CGPoint(x: 20, y: 54), [one, two]), 1)
        XCTAssertNil(PolkaListTouch.beside(CGPoint(x: 20, y: 30), [one, two]), "the button's own")
        XCTAssertEqual(PolkaListTouch.beside(CGPoint(x: 20, y: 106 + PolkaBehavior.touchCatch), [one, two]), 1)
        XCTAssertNil(PolkaListTouch.beside(CGPoint(x: 20, y: 107 + PolkaBehavior.touchCatch), [one, two]))
    }

    /// On the screen: the list hears its fingers once for all its buttons; after a slip the button it came down on is pressed,
    /// after a touch the one beside it, and neither one that cannot act nor one put away.
    func testAListPressesItsButtons() async throws {
        let list = try await shown()
        let heard = (list.gestureRecognizers ?? []).compactMap { $0 as? SheetTouch }
        XCTAssertEqual(heard.count, 1)
        let touch = try XCTUnwrap(heard.first)
        XCTAssertTrue(touch.hears(.direct))
        XCTAssertFalse(touch.hears(.indirectPointer), "a pointer is exact")

        touch.returned(CGPoint(x: 100, y: 24))
        XCTAssertEqual(pressed, ["first"])
        touch.touched(CGPoint(x: 100, y: 24), false)
        XCTAssertEqual(pressed, ["first"], "the system's button has it")
        touch.touched(CGPoint(x: 100, y: 48 + 10), false)
        XCTAssertEqual(pressed, ["first", "first"])
        touch.touched(CGPoint(x: 100, y: 48 + 25), false)
        touch.returned(CGPoint(x: 100, y: 48 + 10))
        touch.returned(CGPoint(x: 100, y: 98 + 24))
        touch.returned(CGPoint(x: 100, y: 196 + 24))
        XCTAssertEqual(pressed, ["first", "first"], "too far, on nothing, on one that cannot act, on one put away")
    }

    /// A switch's touch is its own: the button beside it is not pressed too, nor by a touch between them nearer the switch.
    func testATouchOfASwitchPressesNoButtonBesideIt() async throws {
        let list = try await shown(VStack(spacing: 9) {
            PolkaSwitch(isOn: .constant(false), name: "", hint: nil).fixedSize().polkaSwitchFrame()
            button("under")
        }.frame(width: 200))
        let touch = try XCTUnwrap((list.gestureRecognizers ?? []).compactMap { $0 as? SheetTouch }.first)
        let control = try XCTUnwrap(Self.first(UISwitch.self, in: list))
        let frame = control.convert(control.bounds, to: list)
        touch.touched(CGPoint(x: frame.midX, y: frame.maxY - 1), false)
        touch.touched(CGPoint(x: frame.midX, y: frame.maxY + 3), false)
        XCTAssertEqual(pressed, [])
        touch.touched(CGPoint(x: frame.midX, y: frame.maxY + 7), false)
        XCTAssertEqual(pressed, ["under"], "nearer the button")
    }

    private func button(_ name: String) -> some View {
        Button { self.pressed.append(name) } label: { Color.clear.frame(width: 200, height: 48) }
            .buttonStyle(PolkaPressStyle(cornerRadius: 0))
    }

    /// Three buttons 48 high, 50 from one to the next, in a list.
    private func shown() async throws -> UIScrollView {
        try await shown(VStack(spacing: 50) {
            button("first")
            button("second").disabled(true)
            button("third").polkaAway(true)
        }.frame(width: 200))
    }

    private func shown(_ content: some View) async throws -> UIScrollView {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 200, height: 600)
        window.rootViewController = UIHostingController(rootView: ScrollView { content }.ignoresSafeArea())
        window.isHidden = false
        self.window = window
        try await Task.sleep(for: .milliseconds(300))
        return try XCTUnwrap(Self.first(UIScrollView.self, in: window))
    }

    private static func first<Kind: UIView>(_ kind: Kind.Type, in view: UIView) -> Kind? {
        view as? Kind ?? view.subviews.lazy.compactMap { first(kind, in: $0) }.first
    }
}
