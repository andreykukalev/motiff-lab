import Combine
import Foundation

/// The place left on the paper while the panels are away (kit rules, «Кнопка возврата (NE-06)»; canvas NE-08; issue #1418): two pencil corners
/// the page draws (`wayBack`, page-way-back.ts), whose touch goes back as the shelf's button does (`PolkaWayBack.go`). It only
/// follows where the way leads; the place itself is PolkaWayBack's.
@MainActor
final class PolkaWayBackCorners {
    private let score: ScoreController
    private var following: AnyCancellable?

    init(score: ScoreController) {
        self.score = score
    }

    /// The place to draw by its corners: where `way` leads from the musician's `place`, or with the one a tool took (`taken`), with the panels `away`; nil for none, as where the cursor alone comes back.
    nonisolated static func shown(_ way: PolkaWayBack.Way, from place: Range<Double>?, taken: Range<Double>? = nil, away: Bool) -> Range<Double>? {
        away ? way.leads(from: place, taken: taken)?.place?.ticks : nil
    }

    /// The corners drawn and taken away on the page, told again to a page that shows anew. Once, from the session's `wire`.
    func follow(_ wayBack: PolkaWayBack, panels: PolkaPanelsAway) {
        following = panels.$away.combineLatest(wayBack.$way, score.selectionModel.$selection)
            .map { [selection = score.selectionModel] away, way, now in
                let byTool = now.map(selection.took) == true
                return Self.shown(way, from: byTool ? nil : SelectionSpan(now)?.ticks, taken: byTool ? selection.taken : nil, away: away)
            }
            .removeDuplicates()
            .combineLatest(score.$shown.removeDuplicates())
            .filter { $1 }
            .sink { [weak score] place, _ in
                let given: Any = place.map { ["start": $0.lowerBound, "end": $0.upperBound] as Any } ?? NSNull()
                Task { await score?.scorePage.send(.wayBack, given) }
            }
    }
}
