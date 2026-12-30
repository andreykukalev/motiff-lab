import UIKit

/// The notes' sheet as the musician has it: with only the notes on it (`eye`), or led from outside it, by the frame of the piece's map
/// (`lead`) and by the strip at its right edge (`scrolling`). Both of these are the musician's hand, so while the piece plays the sheet no longer follows the cursor until the next Play or the way back. The
/// cursor, the place and the sound stay.
@MainActor
final class PolkaPieceSheet {
    let scrolling = PolkaScrollWatch()
    /// The eye of the top bar: what of the sheet shows.
    let eye = PolkaNotesOnly()
    private let score: ScoreController
    /// Where the finger wants the sheet, while the page still goes where it wanted it before.
    private var wanted: Range<Double>?
    private var going = false

    init(score: ScoreController) {
        self.score = score
        scrolling.byHand = { [weak score] in Task { await score?.scorePage.send(.byHand) } }
        scrolling.watch(score.webView.scrollView)
    }

    /// The sheet at a stretch of the piece, in ticks; «По страницам» the pages with its middle. The page is asked once at a time, and
    /// then for where the finger is by then. Scrolls the notes; not under the pencil.
    func lead(to stretch: Range<Double>) {
        guard score.shown, !score.covered, !score.ink.down else { return }
        wanted = stretch
        guard !going else { return }
        going = true
        Task {
            while let next = wanted {
                wanted = nil
                await go(to: next)
            }
            going = false
        }
    }

    private func go(to stretch: Range<Double>) async {
        let answer = try? await score.scorePage.call(.showStretch, ["start": stretch.lowerBound, "end": stretch.upperBound])
        // Zoomed in, the page cannot scroll its own view: it answers where that is to stand.
        guard let place = answer as? [String: Any], let x = (place["x"] as? NSNumber)?.doubleValue, let y = (place["y"] as? NSNumber)?.doubleValue else { return }
        let scroll = score.webView.scrollView
        let most = CGPoint(x: max(scroll.contentSize.width - scroll.bounds.width, 0), y: max(scroll.contentSize.height - scroll.bounds.height, 0))
        scroll.setContentOffset(CGPoint(x: min(max(CGFloat(x) * scroll.zoomScale, 0), most.x), y: min(max(CGFloat(y) * scroll.zoomScale, 0), most.y)), animated: false)
    }
}
