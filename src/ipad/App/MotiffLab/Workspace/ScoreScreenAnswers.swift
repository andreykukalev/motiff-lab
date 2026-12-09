import SwiftUI

/// What a tap in an answer of the assistant does to the screen behind the conversation (the Assistant links, 2026-12-09),
/// the one router of the full assistant and the assistant at the selection: the practice action and «Послушать» play the
/// bars, «Выделить» selects them, a place named in an answer is ringed while its card is open with the selection left as
/// it is, the Reference opens where the link says, and the map as its door opens it. A question to ask next is asked by
/// the conversation it came in.
extension ScoreScreenContent {
    func answerAction(_ action: AnswerAction) {
        switch action {
        case let .practise(offer):
            Task { await score.practiseSuggestion(offer, on: player) }
        case let .listen(bars):
            Task { await score.listen(to: bars, on: player) }
        case let .select(bars):
            Task { await score.selectBars(bars) }
        case let .highlight(bars?):
            score.ring(bars: bars, beats: player.barBeats)
        case .highlight(nil):
            // Insights owns the rings (`factChosen`): the answer's put away, its chosen fact's places are ringed again.
            score.highlight(insights.chosen?.places ?? [], scroll: false)
        case let .reference(start):
            referenceStart = start
            change(.open(.reference))
        case .map:
            openDna()
        case .ask:
            break
        }
    }
}
