import Foundation

/// The score screen's part of concert mode (spec score-reading §5, ADR 0036 section 4, v1.7 e-7): the page is told it
/// (`showConcert`: only the pages and the player's marks, ipad-page/page-concert.ts); what the old screen puts away as it
/// comes on is `ScoreWorkspace.concertChanged` (ScoreWorkspaceReactions.swift). The cover over the pages, which takes
/// every touch, is `ConcertCover`; whether the mode is on is `PageViewModel`'s.
extension ScoreController {
    /// Tells the page concert mode on or off, now and after every render (`ScoreRender`).
    func showConcert(_ on: Bool) {
        concertWanted = on
        guard shown else { return }
        Task { await sendConcertNow() }
    }

    func sendConcertNow() async {
        await scorePage.send(.concert, ["on": concertWanted])
    }
}
