import SwiftUI

/// The score screen's part of concert mode (spec score-reading §5, ADR 0036 section 4, v1.7 e-7): the page is told it
/// (`showConcert`: only the pages and the player's marks, ipad-page/page-concert.ts), and as it comes on the screen puts
/// away what it shows besides the pages. The cover over the pages, which takes every touch, is `ConcertCover`; whether the
/// mode is on is `PageViewModel`'s.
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

extension ScoreWorkspace {
    /// Concert mode on or off, or the screen opened in it (E-concert-1): coming on, nothing plays (the music paused, the
    /// metronome and a recording heard stopped), Expand is left and what the player opened goes (the panels, the
    /// assistant's panel, a card at a mark, the Pencil's palette), at the chosen size, the keys and pedals the page's. The
    /// selection stays, hidden, for «Пюпитр».
    func concertChanged(_ on: Bool) {
        score.showConcert(on)
        guard on else { return }
        closedNotes.end() // the plan's «Что не меняется»: concert mode opens closed notes

        if player.state != .stopped { player.toggle() }
        Metronome.shared.stop()
        sources.listening.stop()
        score.focusModel.leave()
        for panel in PanelState.Panel.allCases where panels[panel] { change(.close(panel)) }
        assistant.close()
        score.closePhraseMenu()
        score.sourcesModel.pickMarker(nil)
        score.guitar.closeCard()
        score.penModel.pencilPalette = nil
        if score.zoomed { score.restoreSize() }
        score.focusPage()
    }
}
