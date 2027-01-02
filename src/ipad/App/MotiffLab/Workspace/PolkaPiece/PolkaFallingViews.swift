import SwiftUI

/// «Падающие ноты» on a piece's screen (kit rules, «Падающие ноты»; canvas IN-05…IN-10): the panel at the notes' foot, over the piece's line. The top
/// bar, the line and the shelf stay as they are; the place, Play, repeat and speed act on the same place.

/// Draws a screen by what the panel shows (nil while it is closed), so that the screen is built again when that alone
/// changes and its session is not told.
struct PolkaFallingReader<Content: View>: View {
    @ObservedObject var window: PolkaFallingWindow
    @ViewBuilder let content: (_ shown: PolkaFallingWindow.View?) -> Content

    var body: some View { content(window.shown) }
}

extension PolkaFrameFoot {
    /// «Падающие ноты» showing `shown`; nil while they are closed.
    @MainActor
    static func falling(_ shown: PolkaFallingWindow.View?, _ session: PolkaPieceSession) -> PolkaFrameFoot? {
        guard let shown else { return nil }
        return PolkaFrameFoot(height: lanesHeight) { PolkaFallingPanel(shown: shown, session: session) }
    }

    /// What the sheet of notes leaves of their `room`.
    nonisolated static func lanesHeight(in room: CGSize) -> CGFloat {
        room.height * (1 - (room.width > room.height ? PolkaLaneMeasure.sheetWide : PolkaLaneMeasure.sheetTall))
    }
}

/// The panel: its row and the lanes under it (PolkaLanes).
private struct PolkaFallingPanel: View {
    let shown: PolkaFallingWindow.View
    let session: PolkaPieceSession

    var body: some View {
        let window = session.tools.window
        PolkaLanes(shown: shown, window: window, roll: window.falling.roll, player: session.player, text: session.text, moveSound: session.moveSoundInWindow)
    }
}
