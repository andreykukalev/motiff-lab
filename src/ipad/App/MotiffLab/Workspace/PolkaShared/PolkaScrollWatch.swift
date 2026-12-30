import Combine
import UIKit

/// How far a sheet is scrolled down, for the strip at its right edge (PolkaScrollStrip): it follows the scroll view of the notes, of a
/// PDF or of a recording's wave, tells it only while the sheet moves and `scrollbar-linger` after, or, where the strip `stays`, always,
/// and moves it as the strip is led. The one owner of that.
@MainActor
final class PolkaScrollWatch: ObservableObject {
    /// The part of the sheet in view, in the scroll view's points from its top, and how long the whole is.
    struct Place: Equatable {
        var view: Range<Double>
        var length: Double
    }

    /// The strip never goes (a recording's; canvas ZV-01).
    let stays: Bool
    /// Nil at rest, and for a sheet with nowhere to go.
    @Published private(set) var place: Place?
    /// The strip was taken: the sheet is led as by a finger on the sheet itself.
    var byHand: () -> Void = {}
    private weak var scroll: UIScrollView?
    private var following: AnyCancellable?
    private var rests: Task<Void, Never>?
    private var held = false

    init(stays: Bool = false) {
        self.stays = stays
    }

    /// Follows `scroll` from now on; its own indicator goes, the strip stands in its place.
    func watch(_ scroll: UIScrollView?) {
        guard let scroll, scroll !== self.scroll else { return }
        self.scroll = scroll
        scroll.showsVerticalScrollIndicator = false
        let moves = scroll.publisher(for: \.contentOffset).map(\.y).removeDuplicates().dropFirst()
        let grows = scroll.publisher(for: \.contentSize).map(\.height).removeDuplicates().filter { [stays] _ in stays }
        following = moves.merge(with: grows).sink { [weak self] _ in self?.moved() }
    }

    /// The finger took the strip (`held`) or let it go: it stays under the finger however long that rests. Changes when `place` goes.
    func hold(_ held: Bool) {
        self.held = held
        if held { byHand() }
        linger()
    }

    /// The sheet with its view's top at `top`. Scrolls it.
    func go(to top: Double, animated: Bool = false) {
        guard let scroll else { return }
        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: CGFloat(top) - scroll.adjustedContentInset.top), animated: animated)
    }

    private func moved() {
        guard let scroll, let now = Self.place(offset: scroll.contentOffset.y + scroll.adjustedContentInset.top, room: scroll.bounds.height,
                                               length: scroll.contentSize.height + scroll.adjustedContentInset.top + scroll.adjustedContentInset.bottom)
        else {
            (place, held) = (nil, false)
            return
        }
        if place != now { place = now }
        linger()
    }

    /// Where the view stands; nil where the whole sheet is in it.
    nonisolated static func place(offset: CGFloat, room: CGFloat, length: CGFloat) -> Place? {
        guard room > 0, length > room + 1 else { return nil }
        let top = min(max(offset, 0), length - room)
        return Place(view: Double(top)..<Double(top + room), length: Double(length))
    }

    private func linger() {
        rests?.cancel()
        guard !held, !stays else { return }
        rests = Task { [weak self] in
            try? await Task.sleep(for: .seconds(PolkaBehavior.scrollbarLinger))
            if !Task.isCancelled { self?.place = nil }
        }
    }
}
