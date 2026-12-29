import SwiftUI
import UIKit

// A finger's touch of what scrolls: a panel, the library, a dialog's body (kit rules, «Зоны касания и жесты»; IN-01). The list
// scrolls and its buttons press as the system has them; but once a finger leads the list iPadOS takes the press away, though
// the finger only slipped. So the list hears its fingers as a sheet does (SheetTouch): it comes back, and what the finger
// came down on is touched here; and a touch a little beside a button is the button's (E-near-4).

extension View {
    /// Tells the list round the view what a finger that slipped on the view does, at a place in the view's own points; nil
    /// where that is nothing, so that no button beside it takes a touch that is the view's. The kit's buttons have it of
    /// PolkaPress. In a bar the view is a neighbour, whose half of the way the bar's buttons leave it.
    func polkaListTouch(_ touched: ((CGPoint) -> Void)?) -> some View {
        background(PolkaListRow(touched: touched).accessibilityHidden(true)).modifier(PolkaNeighbour())
    }
}

private struct PolkaPutAwayKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The view keeps its place and is not there to touch (`polkaAway`).
    var polkaPutAway: Bool {
        get { self[PolkaPutAwayKey.self] }
        set { self[PolkaPutAwayKey.self] = newValue }
    }
}

/// Where a view of a list stands in it and what a touch of it does.
private struct PolkaListRow: UIViewRepresentable {
    let touched: ((CGPoint) -> Void)?

    func makeUIView(context: Context) -> PolkaListRowView { PolkaListRowView() }

    func updateUIView(_ view: PolkaListRowView, context: Context) {
        (view.touched, view.away) = (touched, context.environment.polkaPutAway)
    }
}

final class PolkaListRowView: UIView {
    var touched: ((CGPoint) -> Void)?
    var away = false

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("made in code") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { PolkaListTouch.hear(self) }
    }
}

/// The fingers on a list, heard once for all it holds.
@MainActor
enum PolkaListTouch {
    /// Has the list the row stands in hear its fingers: the outermost one, so that a row in a list within a list (the ovals
    /// over the pieces) is touched once.
    static func hear(_ row: UIView) {
        let list = sequence(first: row, next: { $0.superview }).compactMap { $0 as? UIScrollView }.last
        guard let list, !(list.gestureRecognizers ?? []).contains(where: { $0 is SheetTouch }) else { return }
        let touch = SheetTouch()
        // The stylus' and a pointer's touches are exact.
        touch.takes = { $0 == .direct }
        touch.returned = { [weak list] point in if let list { act(at: point, in: list, by: under) } }
        touch.touched = { [weak list] point, _ in if let list { act(at: point, in: list, by: beside) } }
        list.addGestureRecognizer(touch)
    }

    /// Of the views standing at `frames` the one under the point, the smallest where they lie one over another.
    nonisolated static func under(_ point: CGPoint, _ frames: [CGRect]) -> Int? {
        frames.indices.filter { frames[$0].contains(point) }.min { frames[$0].width * frames[$0].height < frames[$1].width * frames[$1].height }
    }

    /// Under the point there is none, whose touch it would be: the nearest no farther than `touch-catch`, so the border between two
    /// is in the middle.
    nonisolated static func beside(_ point: CGPoint, _ frames: [CGRect]) -> Int? {
        let far = frames.map { $0.polkaDistance(to: point) }
        guard !frames.contains(where: { $0.contains(point) }), let nearest = far.indices.min(by: { far[$0] < far[$1] }) else { return nil }
        return far[nearest] <= PolkaBehavior.touchCatch ? nearest : nil
    }

    private static func act(at point: CGPoint, in list: UIScrollView, by choice: (CGPoint, [CGRect]) -> Int?) {
        let standing = rows(in: list, of: list, shown: list.bounds)
        guard let chosen = choice(point, standing.map { $0.frame }) else { return }
        let row = standing[chosen].row
        row.touched?(row.convert(point, from: list))
    }

    /// The rows in view with their frames in the list's space, each cut to what a list within the list shows of it.
    private static func rows(in view: UIView, of list: UIScrollView, shown: CGRect) -> [(frame: CGRect, row: PolkaListRowView)] {
        guard !view.isHidden else { return [] }
        let frame = view.convert(view.bounds, to: list).intersection(shown)
        if let row = view as? PolkaListRowView { return frame.isEmpty || row.away ? [] : [(frame, row)] }
        return view.subviews.flatMap { rows(in: $0, of: list, shown: view is UIScrollView ? frame : shown) }
    }
}

extension CGRect {
    /// How far a place is from the rectangle's edge; 0 on it.
    func polkaDistance(to place: CGPoint) -> CGFloat {
        hypot(max(minX - place.x, place.x - maxX, 0), max(minY - place.y, place.y - maxY, 0))
    }
}
