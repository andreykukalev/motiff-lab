import SwiftUI

/// What stands at the foot of a piece's notes, over the piece's line («Падающие ноты», IN-05), as the frame places it (`PolkaPieceFrame.foot`): how
/// much of the notes' room it takes, and what it holds. Its surface, its coming and going and the notes' way to the room left are the frame's.
struct PolkaFrameFoot {
    /// Its height in the notes' room, with nothing beside them.
    let height: (_ room: CGSize) -> CGFloat
    /// The finger holds its upper edge now.
    let held: Held?
    let view: AnyView

    /// It and the notes under the finger that changes its height (behavior.ru.md, 4.4.9). The notes are laid out once, as it is taken, in the room over the
    /// `lowest` it can be, and then only carried. Let go, they are laid out in the room over its `height`: their page is to come there as `notes` showed it.
    struct Held: Equatable {
        /// Its height under the finger.
        var height: CGFloat
        /// The lowest it can be.
        var lowest: CGFloat
        /// How the notes laid out as it was taken are seen now.
        var notes = PolkaPageMove(scale: 1, move: .zero)
    }

    init(height: @escaping (_ room: CGSize) -> CGFloat, held: Held? = nil, @ViewBuilder view: () -> some View) {
        self.height = height
        self.held = held
        self.view = AnyView(view())
    }

    /// What it takes of the notes' `room`, `held` by a finger or not.
    func takes(of room: CGSize, held: Held?) -> CGFloat { held?.lowest ?? height(room) }

    /// How high it is drawn: under the finger, or on its way with the frame's motion from one height to another (`shown`).
    func drawn(in room: CGSize, held: Held?, shown: PolkaFrameMotion.Shape) -> CGFloat {
        held?.height ?? (shown.foot && shown.room.foot > 0 ? shown.room.foot : height(room))
    }
}

/// A panel and what stands at the notes' foot are never there together: one opened, the other closes (behavior.ru.md, «Падающие ноты и ритм двух рук»).
/// While both are still open, the one opened last is the one seen (`seesFoot`), so the frame goes from one to the other in one motion.
struct PolkaFootOrPanel: ViewModifier {
    private struct Open: Equatable {
        let foot: Bool
        let panel: Bool
    }

    private let now: Open
    @Binding var stood: Bool
    let closeFoot: () -> Void
    let closePanel: () -> Void

    /// `stood`: whether the foot's was open before now; kept here.
    init(foot: Bool, panel: Bool, stood: Binding<Bool>, closeFoot: @escaping () -> Void, closePanel: @escaping () -> Void) {
        now = Open(foot: foot, panel: panel)
        _stood = stood
        self.closeFoot = closeFoot
        self.closePanel = closePanel
    }

    /// Whether of the two open what stands at the foot is seen: it is, unless the panel opened over it.
    nonisolated static func seesFoot(_ foot: Bool, panel: Bool, stood: Bool) -> Bool { foot && !(panel && stood) }

    func body(content: Content) -> some View {
        content.onChange(of: now, initial: true) { _, now in
            guard now.foot, now.panel else { return stood = now.foot }
            if stood { closeFoot() } else { closePanel() }
        }
    }
}
