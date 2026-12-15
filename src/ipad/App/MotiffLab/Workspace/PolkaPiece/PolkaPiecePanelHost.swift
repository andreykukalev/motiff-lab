import SwiftUI

/// Where the side panel stands (kit rules, «Области»: one at a time, it moves the notes aside and never covers them):
/// in landscape on the right, 376 wide, between the top bar and the strip (B-65); in portrait from the bottom over the full
/// width, its height the musician's: «Выше или ниже» in its header takes it between the canvas's height (P-02) and half
/// the notes' room above it, and a drag of its grab handle sets any height between its header and the notes' header-high
/// least.
struct PolkaPiecePanelLayout: Equatable {
    /// The room between the top bar and the strip.
    let room: CGSize
    let landscape: Bool
    /// The height the musician gave the panel in portrait; nil for the canvas's.
    var chosen: CGFloat?

    /// The panel's height in portrait.
    var height: CGFloat {
        min(max(chosen ?? lower, least), most)
    }

    /// The canvas's height (P-02), and the higher one «Выше или ниже» goes to: half of what it leaves the notes.
    var lower: CGFloat { min(PolkaMeasure.panelPortraitHeight, most) }
    var higher: CGFloat { lower + (room.height - lower) / 2 }
    var least: CGFloat { PolkaSize.panelHeader + PolkaSize.panelContext }
    var most: CGFloat { max(room.height - PolkaSize.panelHeader, least) }

    /// What «Выше или ниже» chooses: the higher height from the lower half, else the lower.
    var toggled: CGFloat {
        height < (lower + higher) / 2 ? higher : lower
    }

    /// The notes' room the panel leaves: its width beside it in landscape, its height above it in portrait.
    var notesInset: EdgeInsets {
        landscape ? EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: PolkaSize.panelWidth)
            : EdgeInsets(top: 0, leading: 0, bottom: height, trailing: 0)
    }
}

/// A panel in its place, with what portrait adds: the grab handle on its top edge and «Выше или ниже» in its header.
/// Its first frame is marked (`PolkaSpeed.panelFirstFrame`, begun where it was asked for).
struct PolkaPiecePanelHost<Content: View>: View {
    let layout: PolkaPiecePanelLayout
    let title: String
    let icon: PolkaIconName?
    /// The place the panel is about, in its row under the header.
    var place: PolkaPanelPlace?
    let text: UIText
    let close: () -> Void
    let resize: (CGFloat?) -> Void
    @ViewBuilder let content: Content
    @State private var dragFrom: CGFloat?

    var body: some View {
        PolkaPanel(title: title, icon: icon, place: place, edge: layout.landscape ? .leading : .top,
                   close: PolkaAction(title: text["polkaPiece.closePanel"], perform: close)) {
            if !layout.landscape { higherOrLower }
        } content: {
            content
        } footer: {
            EmptyView()
        }
        .frame(width: layout.landscape ? PolkaSize.panelWidth : nil, height: layout.landscape ? nil : layout.height)
        .overlay(alignment: .top) { if !layout.landscape { grab } }
    }

    private var higherOrLower: some View {
        Button(text["polkaPiece.higherLower"]) { resize(layout.toggled) }
            .buttonStyle(.polka(.normal, place: .panel))
            .accessibilityLabel(text["polkaPiece.higherLower.spoken"])
    }

    /// The grab handle (P-02: 40×5 in `control-border` over the panel's top edge), taken within a touch target.
    private var grab: some View {
        Capsule()
            .fill(PolkaColor.controlBorder)
            .frame(width: PolkaMeasure.grabWidth, height: PolkaMeasure.grabHeight)
            .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            .contentShape(Rectangle())
            .offset(y: -PolkaSize.touchMin / 2)
            .gesture(
                DragGesture()
                    .onChanged { drag in
                        let from = dragFrom ?? layout.height
                        dragFrom = from
                        resize(from - drag.translation.height)
                    }
                    .onEnded { _ in dragFrom = nil }
            )
            .accessibilityHidden(true)
    }
}
