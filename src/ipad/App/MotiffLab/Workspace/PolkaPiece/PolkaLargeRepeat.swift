/// «Повтор» while «Крупно» is open (brief 4.4.10: «место здесь повторяется всегда»): the place repeats there whatever
/// the musician's «Повтор» was, and theirs comes back as «Крупно» closes. It owns only what «Повтор» was before;
/// the repeat itself is the player's (`Player.cycle`), which PolkaPieceTools toggles when this says so.
struct PolkaLargeRepeat: Equatable {
    /// «Повтор» as the musician had it when «Крупно» opened, or when the piece was left in it; nil outside «Крупно».
    var before: Bool?

    /// «Крупно» is `open` and the player repeats or not (`cycle`): whether «Повтор» is to be toggled now. Open, a
    /// repeat that is off goes on, also when it was turned off there; closed, the musician's own comes back. Keeps
    /// what it was as «Крупно» opens and forgets it as it closes.
    mutating func toggles(open: Bool, cycle: Bool) -> Bool {
        if open {
            if before == nil { before = cycle }
            return !cycle
        }
        guard let was = before else { return false }
        before = nil
        return cycle != was
    }
}

/// What the count over the notes was asked for: on or off, and for which place. Music-core's answer is drawn only
/// while the musician has changed neither (E-large-3): an answer for the place before never stands over the new one.
struct PolkaCountAsk: Equatable {
    let on: Bool
    let place: Range<Double>?
}
