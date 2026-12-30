import SwiftUI

/// Where a message stands on the line over the shelf, the notes', a PDF's or a recording's: in its middle, or, where it would lie on
/// what stands at the line's `start`, in the middle of the rest. Beside a `popover` over the shelf's
/// middle, which reaches so far from it, in the half before it, over the line's start too where there is no room.
struct PolkaOnLine<Content: View>: View {
    var start = PolkaSpace.md
    var popover: CGFloat?
    /// Nothing of the line's own picture shows beside the message, as on NE-20, and nothing over the line but the message's own paper where it wraps; a finger still finds it there.
    var clears = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                if let popover {
                    stands(from: start, to: popover)
                    stands(from: PolkaSpace.md, to: popover)
                } else {
                    stands(from: start, to: start)
                    stands(from: start, to: PolkaSpace.md)
                }
            }
            .frame(maxWidth: .infinity)
            if popover != nil { Color.clear.frame(maxWidth: .infinity, maxHeight: 0) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func stands(from leading: CGFloat, to trailing: CGFloat) -> some View {
        content()
            .padding(.leading, leading)
            .padding(.trailing, trailing)
            .frame(maxWidth: .infinity)
            .background(alignment: .bottom) {
                if clears {
                    PolkaColor.paper.frame(height: PolkaSize.stripRest - PolkaSize.lineWidth).padding(.leading, leading).allowsHitTesting(false)
                }
            }
    }
}
