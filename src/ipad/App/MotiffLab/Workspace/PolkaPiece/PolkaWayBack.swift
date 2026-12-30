import Foundation

/// The way back to the place the musician left (kit behaviour, «Уйти и вернуться»; canvas NE-05…NE-09; issue #1418): the one owner of
/// where the shelf's button and the empty frame on the map's line of the piece lead. A new place, however it was chosen, leaves the one before
/// here with the cursor, the repeat, the hand, the speed and «+1 перед местом» as they stood; through a chain of places it stays the own
/// phrase the chain began at (`Way`). It has no time limit, is not kept in the piece's file and ends with the screen. The session
/// tells it what changed the place, and hands the player what comes back.
@MainActor
final class PolkaWayBack: ObservableObject {
    /// How the piece stood when its place was left.
    struct Stood: Equatable {
        /// nil where «С начала пьесы» left the cursor alone.
        var place: SelectionSpan?
        var cursor: Double
        var repeats: Bool
        var hands: PlayerHands
        /// The share of the piece's tempo.
        var tempo: Double
        var leadBar: Bool
    }

    /// The places left, as the rule keeps them; pure (PolkaWayBackTests).
    struct Way: Equatable {
        /// The one a new place left.
        var kept: Stood?
        /// The one taken off, by its cross or by «С начала пьесы», until there is a place again.
        var cleared: Stood?

        /// Where the way leads from `place`; nil where there is nothing to go back to.
        func leads(from place: Range<Double>?) -> Stood? {
            guard let place else { return cleared ?? kept }
            return kept?.place?.ticks == place ? nil : kept
        }

        /// The same from the musician's place (`chosen`), and never to the place that already stands: the one a tool took by itself
        /// (`taken`, PolkaToolsLine) may be the place taken off.
        func leads(from chosen: Range<Double>?, taken: Range<Double>?) -> Stood? {
            guard chosen == nil, let taken else { return leads(from: chosen) }
            return [cleared, kept].compactMap(\.self).first { $0.place?.ticks != taken }
        }

        /// What `stood` left for `place`, nil for none. The own phrase left last stays while the musician goes through places that are
        /// no own phrase (`own`), however many; without one it is the place just left. Come to by another way, it gives its turn to
        /// the place left for it, as the button does.
        mutating func leave(_ stood: Stood, for place: Range<Double>?, own: (Range<Double>) -> Bool) {
            guard let place else {
                cleared = stood
                return
            }
            // A place chosen where there was none: what was taken off before it is what was left.
            let stood = stood.place == nil ? cleared ?? stood : stood
            cleared = nil
            guard let left = stood.place?.ticks else { return }
            let before = kept?.place?.ticks
            if before == place || own(left) || before.map(own) != true { kept = stood }
        }
    }

    @Published private(set) var way = Way()
    /// The place left on the paper while the panels are away.
    let corners: PolkaWayBackCorners
    /// Where the cursor stood before a double tap's first tap moved it.
    var cursor = PolkaCursorReturn()
    /// «Повтор» as the musician has it, also in the window «Падающие ноты»; set once, by the session.
    weak var repeats: PolkaOwnRepeat?
    /// Whether «+1 перед местом» is on; set once, by the session, which owns it.
    var leadBar: () -> Bool = { false }
    /// The way taken, until its place is the place again, and the place it leaves.
    private var going: (to: Stood, from: SelectionSpan?)?
    /// What a gesture left as it began: every change it makes of the place is one leaving.
    private var gesture: (name: String, stood: Stood, way: Way)?
    private let score: ScoreController
    private let player: Player

    init(score: ScoreController, player: Player) {
        self.score = score
        self.player = player
        corners = PolkaWayBackCorners(score: score)
    }

    /// Where the button leads now.
    var leads: Stood? { way.leads(from: chosen?.ticks, taken: score.selectionModel.taken) }

    private var chosen: SelectionSpan? { SelectionSpan(score.selectionModel.chosen) }

    // MARK: - Leaving

    /// The musician's `step` takes the place off or puts another in its stead; before the player follows. Changes `way`.
    func left(by step: SelectionHistory<SelectionSpan>.Step) {
        let after = step.after?.ticks
        var began = (stood: stood(at: step.before, cursor: after.map { cursor.before($0, standing: player.tick, now: .now) } ?? player.tick), way: way)
        if let name = step.gesture {
            if let gesture, gesture.name == name { began = (gesture.stood, gesture.way) }
            gesture = (name, began.stood, began.way)
        }
        leave(began.stood, for: after, from: began.way)
    }

    /// The place is about to be taken off, or the cursor alone moved to the piece's start, from where it stood at `cursor`
    /// («С начала пьесы»). Changes `way`.
    func leftForStart(cursor: Double) {
        leave(stood(at: chosen, cursor: cursor), for: nil, from: way)
    }

    /// A place chosen where there was none. Changes `way`.
    func chose(_ place: Range<Double>) {
        leave(stood(at: nil, cursor: player.tick), for: place, from: way)
    }

    /// The places left as they were before the palm's touch (PolkaPalm), or before the assistant's place (PolkaAssistantActs). Changes `way`.
    func takeBack(to before: Way) {
        if way != before { way = before }
    }

    private func leave(_ stood: Stood, for place: Range<Double>?, from before: Way) {
        var next = before
        let phrases = score.selectionModel.phrases
        next.leave(stood, for: place) { phrases?.place(selected: $0) != nil }
        if way != next { way = next }
    }

    private func stood(at place: SelectionSpan?, cursor: Double) -> Stood {
        Stood(place: place, cursor: cursor, repeats: repeats?.ownRepeat ?? player.cycle, hands: player.sound.hands,
              tempo: player.tempo.share, leadBar: leadBar())
    }

    // MARK: - Going back

    /// The button, and a corner on the paper: the place left comes back with all that stood with it, and the notes go to it; the sound
    /// goes on if it played. The way then leads to the place this left. Changes the place, or the cursor alone.
    func go() {
        guard going == nil, let to = leads else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        guard let place = to.place else {
            way.cleared = nil
            player.apply(.place(to.cursor))
            bring(to)
            Task { await show(to.cursor) }
            return
        }
        going = (to, chosen)
        Task {
            await score.restore(place)
            // Refused, as by notes with fewer bars now, or taken: nothing waits for it. Pressed again meanwhile, the next one is.
            if going?.to == to { going = nil }
            await show(place.ticks.contains(to.cursor) ? to.cursor : place.onset)
        }
    }

    /// Everything as it stood at `before`, with its `way`, once what a touch of the palm's chose has landed; a place taken off is taken off
    /// again. The notes stay where they are, under the stylus. Changes the place, the player and `way`.
    func putBack(_ before: (stood: Stood, way: Way)) async {
        await MusicCore.run {}
        await score.showSelection()
        if let place = before.stood.place {
            going = (before.stood, chosen)
            await score.restore(place)
            going = nil
        } else {
            score.clearSelection(step: false)
            score.focusModel.updatePlayRange()
            player.apply(.place(before.stood.cursor))
            bring(before.stood)
        }
        takeBack(to: before.way)
    }

    /// How everything stands now, for `putBack`.
    var stands: (stood: Stood, way: Way) { (stood(at: chosen, cursor: player.tick), way) }

    /// Brings the notes to `tick`, but not under the stylus, which writes on the bars it came down at.
    private func show(_ tick: Double) async {
        if !score.ink.down { await score.reveal(tick) }
    }

    /// The place changed to `place`, before the player has it: how the piece stood there, if this brought it back, for the player to
    /// take (`bring`). Changes `way`.
    func arrives(at place: ScoreSelection?) -> Stood? {
        guard let (to, from) = going, let place, to.place?.ticks == place.onset..<place.end else { return nil }
        going = nil
        way = from == nil ? Way(kept: way.kept) : Way(kept: stood(at: from, cursor: player.tick))
        return to
    }

    /// The repeat, the hand and the speed as they stood; the cursor stays where it was put. Changes the player.
    func bring(_ stood: Stood) {
        let turns = (repeats?.ownRepeat ?? player.cycle) != stood.repeats
        if turns {
            repeats?.takeRepeat(stood.repeats)
            // Turned on, the repeat has taken the cursor to the place's start.
            player.apply(.place(stood.cursor))
        }
        if player.handsHeld.canSeparate, player.sound.hands != stood.hands { player.sound.hands = stood.hands }
        if player.tempo.share != stood.tempo { player.tempo.share = stood.tempo }
    }
}

extension SelectionSpan {
    var ticks: Range<Double> { onset..<max(end, onset) }
}
