import SwiftUI

/// The bottom drawer (ds.css `.drawer`, the web app's roll drawer): up from the bottom, 40% of the height in landscape and
/// 30% in portrait until the player drags its handle (RollDrawerHeight, #511 section 7.1), its `content` on the surface
/// with the sheet's shadow. One drawer for what the pill's drawer button opens: the piano roll (RollDrawer), or on a guitar
/// version «Гриф» (FretboardDrawer, v1.9 и-2), so both open, resize and go the same way.
struct DrawerFrame<Content: View>: View {
    /// The drawer's name, and what its handle does, for VoiceOver.
    let label: String
    let handleLabel: String
    /// The handle dragged by a distance down (true when let go), and a step of its height up (+1) or down (−1).
    let resize: (_ dy: CGFloat, _ ended: Bool) -> Void
    let step: (_ direction: CGFloat) -> Void
    let close: () -> Void
    @ViewBuilder let content: () -> Content
    /// Whether the press on the handle has moved past a tap, so it resizes rather than puts the drawer away.
    @State private var handleMoved = false

    var body: some View {
        content()
            .padding(.top, CGFloat.ds("s-5"))
            .padding(.horizontal, CGFloat.ds("s-3"))
            .padding(.bottom, CGFloat.ds("s-2"))
            .background(Color.ds("surface"), in: UnevenRoundedRectangle(topLeadingRadius: CGFloat.ds("r-l"), topTrailingRadius: CGFloat.ds("r-l")))
            .overlay(alignment: .top) { handle }
            .dsShadow("shadow-sheet")
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }

    /// The handle over the top of the drawer (#511 section 7.1, the web's `.drawer > .grab`): dragged up the drawer grows,
    /// down it shrinks, dragged nearly away it goes, and a tap puts it away. It is the drawer's own, over no score, so it
    /// never takes a stroke of the Pencil or a selection; it reads the drag on the screen, as the drawer moves under it.
    private var handle: some View {
        Capsule().fill(Color.ds("hairline-strong")).frame(width: 36, height: 4)
            .padding(.top, CGFloat.ds("s-2"))
            .frame(width: CGFloat.ds("h-touch") * 3, height: CGFloat.ds("s-6"), alignment: .top)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { drag in
                        let dy = drag.translation.height
                        if handleMoved || abs(dy) >= RollDrawerHeight.tapDistance {
                            handleMoved = true
                            resize(dy, false)
                        }
                    }
                    .onEnded { drag in
                        let moved = handleMoved
                        handleMoved = false
                        if moved {
                            resize(drag.translation.height, true)
                        } else {
                            close()
                        }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(handleLabel)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { close() }
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(1)
                case .decrement: step(-1)
                @unknown default: break
                }
            }
    }
}

/// Clear selection in a drawer's head (the selection menu gives way to the drawer, #338): its room is kept without a
/// selection, so it appearing moves nothing (#521 18.4). Escape removes the selection too, on the head shown (`live`) and
/// not on unseen ones that measure it.
struct DrawerClearSelection: View {
    /// Whether there is a selection to clear.
    let shown: Bool
    let live: Bool
    let text: UIText
    let clear: () -> Void

    var body: some View {
        Button(action: clear) {
            Icon(name: StylusRules.RingControl.clearSelection.icon)
        }
        .buttonStyle(RollHeadStyle(round: true))
        .keyboardShortcut(live && shown ? KeyboardShortcut(.escape, modifiers: []) : nil)
        .disabled(!shown)
        .opacity(shown ? 1 : 0)
        .accessibilityHidden(!shown)
        .accessibilityLabel(text["menu.clearSelection"])
        .help(text["menu.clearSelection"])
    }
}
