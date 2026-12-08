import SwiftUI

private struct ItemReachKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    /// How tall an item's touch reaches at least (`DSItemStyle`, `BarActionStyle`, `SegmentFill`), its tint as tall as
    /// ever: a strip's fingertip (`h-touch`), set by `DockedStrip` on the bottom shelf (v1.7 e-1, e-2) and by `TopBar` and
    /// `FocusBar` on the top strip's row (v1.11); 0 elsewhere, the item's own height.
    var itemReach: CGFloat {
        get { self[ItemReachKey.self] }
        set { self[ItemReachKey.self] = newValue }
    }
}

extension View {
    /// A popover under an item of a strip (the bar's mode, «Вид», «Инструмент», the switch of views, More, the Contents,
    /// the shelf's tempo and key, the pen palette's layers): the strip's fingertip reach (`itemReach`) is its items' own,
    /// so the popover's rows keep their size (E-bar-10); open, it says so, so a touch on the room beside it only closes it
    /// (`SaysPopoverOpen`, `Strips`, E-popover-1).
    func stripPopover<Content: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) -> some View {
        popover(isPresented: isPresented) {
            content().environment(\.itemReach, 0)
        }
        .modifier(SaysPopoverOpen(isPresented: isPresented))
    }
}
