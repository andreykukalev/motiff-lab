import SwiftUI

/// «Падающие ноты» on a piece's screen (kit rules, «Падающие ноты»; canvas IN-05…IN-10): the panel at the notes' foot, over the piece's line. The top
/// bar, the line and the shelf stay as they are; the place, Play, repeat and speed act on the same place.

/// Draws a screen by what the panel shows (nil while it is not there) and how high it is, so that the screen is built again when that alone
/// changes and its session is not told.
struct PolkaFallingReader<Content: View>: View {
    @ObservedObject var window: PolkaFallingWindow
    @ObservedObject private var height: PolkaFallHeight
    private let content: (_ shown: PolkaFallingWindow.View?) -> Content

    init(window: PolkaFallingWindow, @ViewBuilder content: @escaping (_ shown: PolkaFallingWindow.View?) -> Content) {
        self.window = window
        height = window.height
        self.content = content
    }

    var body: some View { content(window.seen) }
}

/// Tells the panel the notes' whole `room`, and how much of it stands `above` them.
struct PolkaFallRoom: ViewModifier {
    let height: PolkaFallHeight
    let room: CGSize
    let above: CGFloat

    func body(content: Content) -> some View {
        content.onChange(of: PolkaFallHeight.Room(size: room, above: above), initial: true) { _, now in height.stands(in: now) }
    }
}

extension PolkaFrameFoot {
    /// «Падающие ноты» showing `shown`; nil while they are closed.
    @MainActor
    static func falling(_ shown: PolkaFallingWindow.View?, _ session: PolkaPieceSession) -> PolkaFrameFoot? {
        guard let shown else { return nil }
        let height = session.tools.window.height
        return PolkaFrameFoot(height: { height.height(in: $0) }, held: height.held) { PolkaFallingPanel(shown: shown, session: session) }
    }
}

/// The panel: its row and the lanes under it (PolkaLanes).
private struct PolkaFallingPanel: View {
    let shown: PolkaFallingWindow.View
    let session: PolkaPieceSession

    var body: some View {
        let window = session.tools.window
        PolkaLanes(shown: shown, window: window, roll: window.falling.roll, player: session.player, text: session.text, moveSound: session.moveSoundInWindow)
            .overlay(alignment: .top) { PolkaFallHandle(height: window.height, text: session.text) }
    }
}
