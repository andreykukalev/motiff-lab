import Foundation

/// The place the musician left (kit behaviour, «Уйти и вернуться»; canvas NE-06; issue #1418): the one owner of where the empty frame on the
/// piece's map stands. A new place, however it was chosen, and an edge moved leave the one before here; through a chain of places it stays
/// the own phrase the chain began at (`Way`). It has no time limit, is not kept in the piece's file and ends with the screen. The shelf has no
/// button back to it (Andrei, 2 January). The session tells it what changed the place.
@MainActor
final class PolkaWayBack: ObservableObject {
    /// The places left, as the rule keeps them; pure (PolkaWayBackTests).
    struct Way: Equatable {
        /// The one a new place left.
        var kept: Range<Double>?
        /// The one taken off, by its cross, until there is a place again.
        var cleared: Range<Double>?

        /// Where the way leads from `place`; nil where there is nothing to go back to.
        func leads(from place: Range<Double>?) -> Range<Double>? {
            guard let place else { return cleared ?? kept }
            return kept == place ? nil : kept
        }

        /// The same from the musician's place (`chosen`), and never to the place that already stands: the one a tool took by itself
        /// (`taken`, PolkaToolsLine) may be the place taken off.
        func leads(from chosen: Range<Double>?, taken: Range<Double>?) -> Range<Double>? {
            guard chosen == nil, let taken else { return leads(from: chosen) }
            return [cleared, kept].compactMap(\.self).first { $0 != taken }
        }

        /// `left`, nil where there was none, left for `place`, nil for none. The own phrase left last stays while the musician goes through
        /// places that are no own phrase (`own`), however many; without one it is the place just left. Come to by another way, it gives its
        /// turn to the place left for it.
        mutating func leave(_ left: Range<Double>?, for place: Range<Double>?, own: (Range<Double>) -> Bool) {
            guard let place else {
                cleared = left
                return
            }
            // A place chosen where there was none: what was taken off before it is what was left.
            let left = left ?? cleared
            cleared = nil
            guard let left else { return }
            if kept == place || own(left) || kept.map(own) != true { kept = left }
        }
    }

    @Published private(set) var way = Way()
    /// Where the cursor stood before a double tap's first tap moved it.
    var cursor = PolkaCursorReturn()
    /// What a gesture left as it began: every change it makes of the place is one leaving.
    private var gesture: (name: String, left: Range<Double>?, way: Way)?
    /// The musician's last step: the place it led to, and the ways as they were before it.
    private var lastStep: (to: Range<Double>?, way: Way)?
    private let score: ScoreController

    init(score: ScoreController) {
        self.score = score
    }

    /// The place left; nil for none.
    var leads: Range<Double>? { way.leads(from: chosen, taken: score.selectionModel.taken) }

    private var chosen: Range<Double>? { SelectionSpan(score.selectionModel.chosen)?.ticks }

    /// The musician's `step` takes the place off or puts another in its stead. Changes `way`.
    func left(by step: SelectionHistory<SelectionSpan>.Step) {
        let after = step.after?.ticks
        var began = (left: step.before?.ticks, way: way)
        if let name = step.gesture {
            if let gesture, gesture.name == name { began = (gesture.left, gesture.way) }
            gesture = (name, began.left, began.way)
        }
        lastStep = (after, began.way)
        leave(began.left, for: after, from: began.way)
    }

    /// The musician's last step is about to be undone («Вернуть» of an edge moved): the ways are again as they were before it. Changes `way`.
    func undoesLastStep() {
        guard let lastStep, lastStep.to == chosen else { return }
        self.lastStep = nil
        takeBack(to: lastStep.way)
    }

    /// A place chosen where there was none. Changes `way`.
    func chose(_ place: Range<Double>) {
        leave(nil, for: place, from: way)
    }

    /// The places left as they were before the palm's touch (PolkaPalm), or before the assistant's place (PolkaAssistantActs). Changes `way`.
    func takeBack(to before: Way) {
        if way != before { way = before }
    }

    private func leave(_ left: Range<Double>?, for place: Range<Double>?, from before: Way) {
        var next = before
        let phrases = score.selectionModel.phrases
        next.leave(left, for: place) { phrases?.place(selected: $0) != nil }
        if way != next { way = next }
    }
}

extension SelectionSpan {
    var ticks: Range<Double> { onset..<max(end, onset) }
}
