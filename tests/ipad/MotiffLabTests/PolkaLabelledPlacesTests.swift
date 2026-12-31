import SwiftUI
import XCTest

@testable import MotiffLab

/// Two places of a label side by side over the notes and the panels put away (PolkaLabelledPlaces; canvas T-05): which of its points
/// are empty paper, asked of the view on the screen as a finger asks.
@MainActor
final class PolkaLabelledPlacesTests: XCTestCase {
    private let panels = PolkaPanelsAway()
    private let room = CGSize(width: 800, height: 700)
    private var window: UIWindow?

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
    }

    /// The margins, what is under the two and between them are paper; the notes and the Plays are not. With the
    /// panels away the Plays' places are paper too, and the notes still are not.
    func testAllButTheNotesAndTheControlsIsPaper() async throws {
        try await show()
        let plays = PolkaCompareMeasure.edge + PolkaSize.touchMin / 2, notes = room.width / 2
        XCTAssertEqual(taken(at: 6), 0, "the margin")
        let engraved = taken(at: notes)
        XCTAssertGreaterThanOrEqual(taken(at: plays), engraved + 2 * PolkaCompareMeasure.play - 4, "a Play each over its notes")
        XCTAssertGreaterThanOrEqual(engraved, 2 * PolkaSize.touchMin - 4, "the room of the notes of each")
        XCTAssertLessThan(engraved, room.height / 2, "the rest is paper")

        panels.paperTouched()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertTrue(panels.away)
        XCTAssertEqual(taken(at: plays), engraved, "where the Plays were")
        XCTAssertEqual(taken(at: notes), engraved, "the notes where they were")
    }

    /// How many points of the view's column at `x` a touch of the paper does not reach.
    private func taken(at x: CGFloat) -> CGFloat {
        CGFloat(stride(from: 1, to: room.height, by: 1).filter { !paper(CGPoint(x: x, y: $0)) }.count)
    }

    private func paper(_ point: CGPoint) -> Bool {
        window?.hitTest(point, with: nil)?.gestureRecognizers?.contains { $0 is SheetTouch } ?? false
    }

    private func show() async throws {
        let places = ["К Элизе", "Менуэт"].map { PolkaLabelledPlace(title: $0, address: BarSpan(bars: 1...1)) }
        let view = PolkaLabelledPlaces(places: places, sounding: nil, unavailable: nil, text: UIText(language: "ru"), panels: panels, paper: panels.paperTouched,
                                       listen: { _ in }, open: { _ in })
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: room)
        window.rootViewController = UIHostingController(rootView: view.ignoresSafeArea())
        window.isHidden = false
        self.window = window
        try await Task.sleep(for: .milliseconds(300))
    }
}
