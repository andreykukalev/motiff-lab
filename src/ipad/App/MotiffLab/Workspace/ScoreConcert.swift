import Foundation

/// The score screen's part of concert mode (spec score-reading §5, ADR 0036 section 4, v1.7 e-7): the page is told it
/// (`showConcert`: only the pages and the player's marks, ipad-page/page-concert.ts). Whether the mode is on is `PageViewModel`'s.
extension ScoreController {
    /// Tells the page concert mode on or off, now and after every render (`ScoreRender`).
    func showConcert(_ on: Bool) {
        concertWanted = on
        stylus.look()
        guard shown else { return }
        Task { await sendConcertNow() }
    }

    func sendConcertNow() async {
        await scorePage.send(.concert, ["on": concertWanted])
    }
}
