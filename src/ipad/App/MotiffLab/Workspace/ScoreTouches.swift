import WebKit

/// The gestures of the hand over the notes that UIKit hears, not the page: two fingers tapped twice, which bring the chosen
/// size back, and a touch that slipped (SheetTouch), of which the browser makes no click. The page is told of every touch
/// (`touched`, ipad-page/page-touch.ts), as only it knows which it has had a click of and which a gesture took.
@MainActor
enum ScoreTouches {
    /// Follows the hand on the score's pages; once, as the score is made.
    static func follow(_ score: ScoreController) {
        let web = score.webView
        score.pageTurns.attach(to: web, swipes: false)
        score.pageTurns.restores = { [weak score] in score.map { $0.turnsPages && !$0.stylus.hand.rests } ?? false }
        score.pageTurns.restored = { [weak score] in score?.restoreSize() }
        let touch = SheetTouch()
        // A mouse's and a trackpad's click is the page's own.
        touch.takes = { [weak score] type in type != .indirectPointer && score?.ink.leaves(type) ?? false }
        touch.touched = { [weak score, weak web] point, held in
            guard let score, let web, score.shown else { return }
            var at: [String: Any] = web.pagePoint(point)
            at["held"] = held
            Task { await score.scorePage.send(.touched, at) }
        }
        web.addGestureRecognizer(touch)
    }
}

extension WKWebView {
    /// A point of the web view in its page's pixels, as the page measures its bars and marks.
    func pagePoint(_ point: CGPoint) -> [String: Double] {
        let inPage = scrollView.convert(point, from: self)
        return ["x": inPage.x / shownZoom, "y": inPage.y / shownZoom]
    }

    /// How large the page is shown, by the hand's pinch too: not WebKit's `pageZoom`, which is the app's to set.
    var shownZoom: CGFloat { max(scrollView.zoomScale, 0.01) }
}
