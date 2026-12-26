import UIKit

/// A line of the notes on the screen: a place on it, in ticks, and the height its middle stands at, in the window's points.
struct ScoreLineStand: Equatable, Sendable {
    let tick: Double
    let y: CGFloat
}

/// The notes as «PDF | Ноты» asks them for the line in view (`PolkaPdfSameLine`).
@MainActor
protocol LineStands {
    /// Two pages stand side by side, whole both, so no line of them is the one in view.
    var showsTwo: Bool { get }
    /// The line with `tick` while it is on the screen, else the one in the middle of the view; nil before the pages are drawn.
    func inView(holding tick: Double?) async -> ScoreLineStand?
    /// The line in view (`inView`) once the notes have come where they were brought.
    func atRest(holding tick: Double?) async -> ScoreLineStand?
    /// Brings the line with a place to its height, as near as the notes reach. False where the notes have no such place or are
    /// not drawn.
    func stand(on line: ScoreLineStand) async -> Bool
}

/// Which line of the notes is in view and how high, and the notes brought to one at its height (#1352): both asked of the
/// page (`placeAt`, `lineAt`, `standAt`), the heights the web view's, whatever its zoom.
@MainActor
struct ScoreLines: LineStands {
    private let score: ScoreController
    private var scroll: UIScrollView { score.webView.scrollView }

    init(_ score: ScoreController) { self.score = score }

    var showsTwo: Bool { score.turnsPages && score.pages.last > score.pages.first }

    func inView(holding tick: Double?) async -> ScoreLineStand? {
        guard score.rendered, score.webView.window != nil else { return nil }
        let room = scroll.convert(scroll.bounds, to: nil)
        if let tick, let line = await line(holding: tick), (room.minY...room.maxY).contains(line.y) { return line }
        let middle = Double(scroll.bounds.midY / max(scroll.zoomScale, 0.01))
        guard let place = ViewAnchor(page: try? await score.scorePage.call(.placeAt, ["y": middle])) else { return nil }
        return await line(holding: place.key)
    }

    /// The web view tells its scroll only with a frame after it.
    func atRest(holding tick: Double?) async -> ScoreLineStand? {
        try? await Task.sleep(for: .milliseconds(100))
        return await inView(holding: tick)
    }

    private func line(holding tick: Double) async -> ScoreLineStand? {
        guard let middle = try? await score.scorePage.call(.lineAt, ViewAnchor(key: tick, fraction: 0.5).page) as? NSNumber else { return nil }
        return ScoreLineStand(tick: tick, y: scroll.convert(CGPoint(x: 0, y: CGFloat(middle.doubleValue) * scroll.zoomScale), to: nil).y)
    }

    /// While the pages turn, on their view at the chosen size.
    func stand(on line: ScoreLineStand) async -> Bool {
        guard score.rendered, score.webView.window != nil else { return false }
        let down = scroll.convert(CGPoint(x: 0, y: line.y), from: nil).y - scroll.contentOffset.y
        let place = ViewAnchor(key: line.tick, fraction: 0.5).page
        if score.turnsPages {
            if score.zoomed { score.restoreZoom() }
            return await (try? score.scorePage.call(.standAt, place.merging(["y": Double(down)]) { $1 })) as? Bool ?? false
        }
        guard let middle = try? await score.scorePage.call(.lineAt, place) as? NSNumber else { return false }
        scroll.show(y: CGFloat(middle.doubleValue) * scroll.zoomScale - down, x: scroll.contentOffset.x)
        return true
    }
}

extension UIScrollView {
    /// Scrolls at once to the place `y` down and `x` across the content, within what it reaches.
    func show(y: CGFloat, x: CGFloat) {
        let lowest = -adjustedContentInset.top
        let highest = max(lowest, contentSize.height + adjustedContentInset.bottom - bounds.height)
        setContentOffset(CGPoint(x: min(max(x, 0), max(0, contentSize.width - bounds.width)), y: min(max(y, lowest), highest)), animated: false)
    }
}
