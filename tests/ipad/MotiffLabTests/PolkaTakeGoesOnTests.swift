import SwiftUI
import XCTest

@testable import MotiffLab

/// A take being recorded while panels open and close over the notes (behavior.md, part 10; E-takes-3): it goes on, its count too, and is
/// kept only as the notes go from view.
@MainActor
final class PolkaTakeGoesOnTests: XCTestCase {
    func testClosingThePanelLeavesTheRecording() async throws {
        WalkMicrophone.asked = PretendedMicrophone()
        defer { WalkMicrophone.asked = nil }
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_792, title: "None", pages: [], timemap: ""))
        session.score.scorePage = RecordingScorePage()
        session.wire()
        let on = OnTheScreen()
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        window.rootViewController = UIHostingController(rootView: Under(session: session, on: on))
        window.isHidden = false
        defer { window.isHidden = true }
        on.open.shown = .tools
        await until { on.drawn == .tools }
        let refused = await session.tools.takes.run.start()
        XCTAssertNil(refused)
        for panel in [nil, .assistant, .tools, .metronome, nil] as [PolkaPieceScreen.Panel?] {
            on.open.shown = panel
            await until { on.drawn == panel }
            // SwiftUI drops a third change told within one frame, and no one presses so fast.
            try await Task.sleep(for: .milliseconds(50))
            XCTAssertEqual(on.drawn, panel)
            XCTAssertTrue(session.tools.takes.recording, "\(String(describing: panel))")
        }
        on.notesSeen = false
        await until { !session.tools.takes.recording }
        XCTAssertFalse(session.tools.takes.recording, "the notes covered or read at sight: kept, and the microphone off")
    }
}

@MainActor
private final class OnTheScreen: ObservableObject {
    @Published var open = PolkaOpenPanel()
    let cards = PolkaToolCards()
    @Published var notesSeen = true
    /// The panel the screen took notice of last.
    var drawn: PolkaPieceScreen.Panel?
}

private struct Under: View {
    let session: PolkaPieceSession
    @ObservedObject var on: OnTheScreen

    var body: some View {
        // Drawn anew with every panel, so that each has a frame of its own.
        Text(verbatim: String(describing: on.open.kept))
            .modifier(PolkaToolsGoOn(session: session, cards: on.cards, open: $on.open, notesSeen: on.notesSeen, away: false))
            .onChange(of: on.open.kept, initial: true) { _, now in on.drawn = now }
    }
}
