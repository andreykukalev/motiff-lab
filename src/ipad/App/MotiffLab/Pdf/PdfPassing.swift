import PDFKit
import UIKit

/// The PDF's pages on their way (kit rules, «Движение», 30.12; behavior.ru.md, part 10; canvas TL-04): a sheet turned goes the way one leafs,
/// «Полстраницы вперёд» changes only the half that is another, and one view of the pages shows through the other. The pages are at once where
/// they are to be, for the next touch; what was seen is a picture. Turned again half-way, the sheets go on from where they are, back too (E-motion-7).
/// With «Уменьшение движения» all of it is at once.
enum PdfRow {
    /// The sheets of a turn by `step` (1 forward, -1 back) in a room `width` wide: where the pictures seen so far, at `sheets` from the pages in view
    /// before it, stand from those in view now, nil for one no longer seen; and where these begin, the row being `at` on its way.
    nonisolated static func turned(_ sheets: [CGFloat], at: CGFloat, by step: Int, width: CGFloat) -> (sheets: [CGFloat?], start: CGFloat) {
        let by = CGFloat(step) * width
        let start = at + by
        return (sheets.map { sheet in
            let now = sheet - by
            // Back at the pages that left: these are they, live. Else those that pass the view on the way are seen, not those that have left it.
            let (from, to) = (now + start, now)
            return abs(now) < 1 || max(from, to) <= -width || min(from, to) >= width ? nil : now
        }, start)
    }

    /// Whether a turn by `step` comes before the last one, still `at` from its end, was half seen (a key held down): the pages then show at once,
    /// for what is seen not to fall behind them.
    nonisolated static func outruns(_ step: Int, at: CGFloat, width: CGFloat) -> Bool {
        at * CGFloat(step) > width / 2
    }
}

/// What was seen of the pages, over them while they are on their way. The one owner of that motion: gone, the pages stand.
final class PdfPassing: UIView {
    /// The sheets of a row, each a picture, by its place from the pages in view; none in a picture of the whole view.
    fileprivate let row = UIView()
    fileprivate let animator = PolkaMotion.panelAnimator()
    /// The sheets alone pass: a turn meanwhile goes on with them.
    fileprivate let passesWhole: Bool

    fileprivate init(over pages: BarPdfView, passesWhole: Bool) {
        self.passesWhole = passesWhole
        super.init(frame: pages.bounds)
        clipsToBounds = true
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        row.frame = bounds
        addSubview(row)
        pages.clipsToBounds = true
        pages.addSubview(self)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }
}

/// What sets the pages on their way (`BarPdfView.way`).
@MainActor
struct PdfWay {
    let pages: BarPdfView

    private var passing: PdfPassing? { pages.subviews.lazy.compactMap { $0 as? PdfPassing }.first }

    /// Whether the pages are seen on their way: they are on the screen, at a place of their own.
    private var isSeen: Bool {
        pages.window != nil && pages.rests.placed != nil && pages.alpha > 0 && !UIAccessibility.isReduceMotionEnabled
    }

    /// The pages stand where they are to be, and nothing of their way is left. Answers how far from there they were seen.
    @discardableResult
    func stop() -> CGFloat {
        var at: CGFloat = 0
        if let passing {
            passing.animator.stopAnimation(true)
            passing.removeFromSuperview()
            at = pages.scroll?.transform.tx ?? 0
            pages.scroll?.transform = .identity
        }
        // A page on its way by a part of itself too (`ride`).
        pages.scroll?.layer.removeAllAnimations()
        return at
    }

    /// `change` brings the pages `by` away into the view: the sheet goes the way one leafs, all of it, or, where the next page's top was over
    /// it already, what is under that; 0: the same pages at another size, one through the other.
    func leaf(_ by: Int, _ change: () -> Void) {
        guard by != 0 else { return dissolve(change) }
        pass(by.signum()) {
            let above = by == 1 ? partsAhead()?.above : nil
            change()
            return above
        }
    }

    /// `change` shows the next page's top half over the page (`by` 1), or the page whole again (-1): what is under it stands.
    func half(_ by: Int, _ change: () -> Void) {
        pass(by.signum()) {
            let below = partsAhead()?.below
            change()
            return partsAhead()?.below ?? below
        }
    }

    /// `change` brings other pages into the view, `step` views away (1 forward, -1 back), and answers which part of the view stays as it is;
    /// nil: none.
    private func pass(_ step: Int, _ change: () -> CGRect?) {
        // The pictures are of the screen as it is, whatever is told to the views meanwhile.
        guard isSeen, let scroll = pages.scroll, let sheet = scroll.snapshotView(afterScreenUpdates: false),
              let whole = pages.snapshotView(afterScreenUpdates: false) else {
            stop()
            _ = change()
            return
        }
        let before = passing
        let at = stop()
        let stands = change()
        guard !PdfRow.outruns(step, at: at, width: pages.bounds.width) else { return }
        // Over a half that stands the row is no longer one: what is seen of it goes as a whole.
        let goesOn = before?.passesWhole != false && stands == nil
        let former = goesOn ? before?.row.subviews ?? [] : []
        let turned = PdfRow.turned(former.map(\.frame.minX) + [0], at: goesOn ? at : 0, by: step, width: pages.bounds.width)
        let now = PdfPassing(over: pages, passesWhole: stands == nil)
        for (picture, place) in zip(former + [goesOn ? sheet : whole], turned.sheets) {
            guard let place else { continue }
            picture.frame = pages.bounds.offsetBy(dx: place, dy: 0)
            now.row.addSubview(picture)
        }
        if let stands, let still = pages.resizableSnapshotView(from: stands, afterScreenUpdates: false, withCapInsets: .zero) {
            still.frame = stands
            now.addSubview(still)
        }
        let start = CGAffineTransform(translationX: turned.start, y: 0)
        (now.row.transform, scroll.transform) = (start, start)
        run(now) { (now.row.transform, scroll.transform) = (.identity, .identity) }
    }

    /// `change` shows the pages another way in the same room: the former view gives way to it in place.
    func dissolve(_ change: () -> Void) {
        guard isSeen, let seen = pages.snapshotView(afterScreenUpdates: false) else {
            stop()
            return change()
        }
        stop()
        change()
        let now = PdfPassing(over: pages, passesWhole: false)
        now.row.addSubview(seen)
        run(now) { now.alpha = 0 }
    }

    /// A page taller than the room goes by a part of itself, `change` moving it.
    func ride(_ change: @escaping () -> Void) {
        guard isSeen else { return change() }
        let animator = PolkaMotion.panelAnimator()
        animator.addAnimations(change)
        animator.startAnimation()
    }

    private func run(_ passing: PdfPassing, _ change: @escaping () -> Void) {
        passing.animator.addAnimations(change)
        passing.animator.addCompletion { [weak passing] _ in passing?.removeFromSuperview() }
        passing.animator.startAnimation()
    }

    /// The view above and below the line where the next page's top ends; nil while that is not shown.
    private func partsAhead() -> (above: CGRect, below: CGRect)? {
        pages.ahead.map { ahead in
            let line = pages.convert(ahead.bounds, from: ahead).maxY
            let parts = pages.bounds.divided(atDistance: line, from: .minYEdge)
            return (parts.slice, parts.remainder)
        }
    }
}
