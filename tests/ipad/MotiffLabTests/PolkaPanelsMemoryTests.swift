import SwiftUI
import XCTest
@testable import MotiffLab

/// How a panel comes back as it was left (IN-02; PolkaPanelsMemory): one memory for an open piece, each panel's own scroll and
/// what is opened out in it, begun anew at another place.
@MainActor
final class PolkaPanelsMemoryTests: XCTestCase {
    func testAPanelIsAsItWasLeftUntilItsPlaceChanges() {
        let memory = PolkaPanelsMemory(), fingers = PolkaPieceScreen.Panel.fingering
        memory.left(fingers, at: 0..<480).scroll = 120
        memory.left(fingers, at: 0..<480).opened = ["basis"]
        memory.left(PolkaPieceScreen.Panel.phrases).scroll = 40
        XCTAssertEqual(memory.left(fingers, at: 0..<480).scroll, 120)
        XCTAssertEqual(memory.left(fingers, at: 0..<480).opened, ["basis"])
        XCTAssertEqual(memory.left(fingers, at: 480..<960).scroll, 0, "another place from its start")
        XCTAssertTrue(memory.left(fingers, at: 0..<480).opened.isEmpty, "and the first one too, chosen again")
        XCTAssertEqual(memory.left(PolkaPieceScreen.Panel.phrases).scroll, 40, "each panel its own")
    }

    func testWhatIsOfThePlaceBeginsAnewWithIt() {
        for panel in [PolkaPieceScreen.Panel.takes, .chords, .signs, .fingering, .rhythmFacts] { XCTAssertTrue(panel.isAboutPlace, "\(panel)") }
        for panel in [PolkaPieceScreen.Panel.tools, .phrases, .metronome, .rhythm, .reading, .assistant] { XCTAssertFalse(panel.isAboutPlace, "\(panel)") }
    }

    func testAPanelComesBackAsFarAsWhatItHoldsReaches() {
        XCTAssertEqual(PolkaPanelLeft.reach(300, content: 1_000, room: 400), 300)
        XCTAssertEqual(PolkaPanelLeft.reach(300, content: 500, room: 400), 100, "what it holds is shorter now")
        XCTAssertEqual(PolkaPanelLeft.reach(300, content: 200, room: 400), 0)
    }

    /// Opened again, the panel is scrolled where it was, what it holds coming later than the panel; behind the notes with another
    /// place, it is at its top.
    func testThePanelsScrollIsKeptAndBroughtBack() async throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 400)), left = PolkaPanelLeft()
        defer { window.isHidden = true }
        func show(_ height: CGFloat, _ left: PolkaPanelLeft, unseen: Bool = false) -> Scrolled { Scrolled(height: height, left: left, unseen: unseen) }
        left.scroll = 250
        let host = UIHostingController(rootView: show(100, left))
        window.rootViewController = host
        window.isHidden = false
        await until { Self.scroll(in: window) != nil }
        XCTAssertEqual(left.scroll, 250, "not lost while what it holds is on its way")
        host.rootView = show(2_000, left)
        await until { Self.scroll(in: window)?.contentOffset.y == 250 }
        let scroll = try XCTUnwrap(Self.scroll(in: window))
        XCTAssertEqual(scroll.contentOffset.y, 250)
        scroll.contentOffset.y = 400
        XCTAssertEqual(left.scroll, 400)

        let seen = PolkaPanelLeft()
        host.rootView = show(2_000, seen)
        await until { seen.scroll == 400 }
        XCTAssertEqual(scroll.contentOffset.y, 400, "another place chosen beside the open panel moves nothing in it")
        let behind = PolkaPanelLeft()
        host.rootView = show(2_000, behind, unseen: true)
        await until { scroll.contentOffset.y == 0 }
        XCTAssertEqual(scroll.contentOffset.y, 0)
        XCTAssertEqual(behind.scroll, 0)
    }

    private static func scroll(in view: UIView) -> UIScrollView? {
        (view as? UIScrollView) ?? view.subviews.lazy.compactMap { scroll(in: $0) }.first
    }
}

/// What a panel scrolls, `height` high.
private struct Scrolled: View {
    let height: CGFloat
    let left: PolkaPanelLeft
    let unseen: Bool

    var body: some View {
        ScrollView {
            Color.clear.frame(height: height).background { PolkaPanelScroll(left: left, unseen: unseen) }
        }
        .ignoresSafeArea()
    }
}
