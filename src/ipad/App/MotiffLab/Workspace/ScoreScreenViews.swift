import SwiftUI
import WebKit

/// Where the score's page is scrolled to, as a place in the notes (the page's `placeAt`, `lineAt`, `standAt`): the scroll view's top
/// in the document's points (its offset over its zoom) and back; and back where the player stopped (#327), once the
/// pages are drawn.
extension ScoreController {
    /// The place at the top of the view, its zoom, and how far across the page it is as a share of its width.
    typealias ViewKept = (place: ViewAnchor?, zoom: Double, left: Double)

    /// Waits for the pages to be drawn; false when they were not within ten seconds.
    func whenRendered() async -> Bool {
        var waited = 0
        while !rendered && waited < 100 {
            try? await Task.sleep(nanoseconds: 100_000_000)
            waited += 1
        }
        return rendered
    }

    /// Back where the player stopped (#327): the passage selected, and the line with the cursor in
    /// view. It waits for the page to be drawn, so the selection is drawn on it with its phrase. The cursor itself is the
    /// player's. False where the page was not drawn, and nothing is changed.
    func arrive(at place: ResumePlace) async -> Bool {
        guard await whenRendered(), piece != nil else { return false }
        if let passage = place.passage { await select(passage.lowerBound, passage.upperBound, step: false) }
        await reveal(place.at)
        return true
    }

    /// The place at the top of the view, the page's zoom and how far across it is; nil before the pages are drawn, and
    /// while they are held out of sight on their way to the view kept (E-switch-4: the player saw none of them yet).
    func viewPlace() async -> ViewKept? {
        guard rendered, webView.alpha > 0.99 else { return nil }
        let scroll = webView.scrollView
        let zoom = max(Double(scroll.zoomScale), 0.01)
        let y = Double(scroll.contentOffset.y) / zoom
        let answer = try? await scorePage.call(.placeAt, ["y": y])
        return (ViewAnchor(page: answer), zoom, Double(scroll.contentOffset.x) / max(Double(scroll.contentSize.width), 1))
    }

    /// Back at the zoom and the place kept, within what the scroll view reaches.
    func showPlace(_ place: ViewAnchor?, zoom: Double, left: Double) async {
        guard rendered else { return }
        let scroll = webView.scrollView
        let scale = min(max(CGFloat(zoom), scroll.minimumZoomScale), scroll.maximumZoomScale)
        if abs(scroll.zoomScale - scale) > 0.001 { scroll.setZoomScale(scale, animated: false) }
        guard let place else { return }
        // «По страницам»: the view that holds the place opens (page-navigation.ts `standAt`), its bar at the top; the row's offset kept may be
        // from «Лентой», chosen on the PDF meanwhile, or from another size (E-score-27).
        if turnsPages {
            await scorePage.send(.standAt, place.page)
            return
        }
        guard let line = try? await scorePage.call(.lineAt, place.page) as? NSNumber
        else { return }
        scroll.show(y: CGFloat(line.doubleValue) * scroll.zoomScale, x: CGFloat(left) * scroll.contentSize.width)
    }
}
