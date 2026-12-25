import SwiftUI
import XCTest

@testable import MotiffLab

/// Views made ahead of the touch that shows them (PolkaMadeAhead, #1262): once a run, when the screen is ready, and gone
/// again.
@MainActor
final class PolkaMadeAheadTests: XCTestCase {
    private var made = 0
    private var gone = 0

    func testTheContentIsMadeOnceARunAndTakenAway() async throws {
        let once = PolkaOnceARun()
        try await show(once: once) { true }
        XCTAssertEqual([made, gone], [1, 1])
        try await show(once: once) { true }
        XCTAssertEqual([made, gone], [1, 1], "a second screen does not make it again")
    }

    func testAScreenThatIsNeverReadyLeavesItToTheNext() async throws {
        let once = PolkaOnceARun()
        try await show(once: once) { false }
        XCTAssertEqual(made, 0)
        try await show(once: once) { true }
        XCTAssertEqual([made, gone], [1, 1])
    }

    /// A screen with the content behind it, in view for a moment.
    private func show(once: PolkaOnceARun, ready: @escaping () async -> Bool) async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: PolkaMadeAhead(once: once, ready: ready) {
            Text("70 %").onAppear { self.made += 1 }.onDisappear { self.gone += 1 }
        })
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(for: .milliseconds(300))
        // On a busy Mac what was made goes later than that.
        for _ in 0..<100 where made > gone { try await Task.sleep(for: .milliseconds(20)) }
    }
}
