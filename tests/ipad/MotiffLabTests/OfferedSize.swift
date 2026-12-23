import SwiftUI

/// The size a view takes when it is offered a width, as a stack beside it would be told, for the tests of what is never
/// cut in a narrow room.
@MainActor
enum OfferedSize {
    static func of(_ view: some View, width: CGFloat?, at size: DynamicTypeSize = .large) -> CGSize {
        let offer = Offer(offered: width)
        return UIHostingController(rootView: offer { view }.environment(\.dynamicTypeSize, size))
            .sizeThatFits(in: CGSize(width: 2_000, height: 2_000))
    }

    private struct Offer: Layout {
        let offered: CGFloat?

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            subviews[0].sizeThatFits(ProposedViewSize(width: offered, height: nil))
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}
