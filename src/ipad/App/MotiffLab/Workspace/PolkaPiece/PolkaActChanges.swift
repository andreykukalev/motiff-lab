import Foundation

/// What of the piece's screen an action by words changes, each with an owner of its own that takes it back.
enum PolkaActPart: CaseIterable {
    case labels, bookmarks, phrases, beside, hands, speed, repeats, place, cursor, sound
}

/// How one part stands.
enum PolkaActValue: Equatable {
    case labels([PlaceLabelEntry])
    case bookmarks([Bookmark])
    case phrases(PhraseState?)
    case beside(PolkaPlacesBeside.Shown?)
    case hands(PlayerHands)
    /// With «Ускорять по кругу» while it runs, which any other tempo and another place end.
    case tempo(Double, ramp: TempoRamp.Run? = nil)
    /// nil with no place: nothing repeats.
    case repeats(Bool?)
    case place(SelectionSpan?)
    /// The sound's position, which moves by itself once the piece plays.
    case cursor(Double, playing: Bool)
    case sound(Bool)

    /// Whether the part is as here `now`, a cursor to the tick; a ramp that went on by itself is the same one.
    func isSame(_ now: PolkaActValue) -> Bool {
        switch (self, now) {
        case let (.cursor(at, _), .cursor(here, _)): abs(at - here) < 1
        case let (.tempo(_, ramp?), .tempo(_, going?)): ramp.passage == going.passage
        default: self == now
        }
    }

    /// Whether the part, left so by an action, was not changed by the musician until `now`: a cursor left playing went on
    /// with the sound, wherever it is.
    func stands(_ now: PolkaActValue) -> Bool {
        if case .cursor(_, playing: true) = self { return true }
        return isSame(now)
    }
}

/// What the actions of one question changed: how each part stood before them and after. Pure.
struct PolkaActChanges {
    /// Where the cursor stood before the first of them, for the place that comes back.
    private(set) var cursor: Double = 0
    private var before: [PolkaActPart: PolkaActValue] = [:]
    private var after: [PolkaActPart: PolkaActValue] = [:]
    /// Whether the cursor was what one of them was asked to move («Покажи 12»); else it only went along, with a place, the
    /// sound or «Повтор».
    private var cursorAsked = false
    /// Between two of them the musician changed what both did.
    private var broken = false

    var parts: Set<PolkaActPart> { Set(before.keys) }

    /// Whether anything stands otherwise than it did.
    var any: Bool { before.contains { part, value in after[part].map { !value.isSame($0) } ?? false } }

    /// One action done: how the parts it changes stood `from` and `to`, and the cursor before it.
    mutating func note(_ from: PolkaActNow, _ to: PolkaActNow, cursor: Double, cursorAsked: Bool = false) {
        if before.isEmpty { self.cursor = cursor }
        if cursorAsked { self.cursorAsked = true }
        for (part, value) in from.values {
            if let left = after[part] {
                if !left.stands(value), part != .cursor || self.cursorAsked { broken = true }
            } else if part != .cursor, let left = to.values[part], value.isSame(left) {
                // Left as it was, it is none of theirs: the music may end by itself before the next of them.
                continue
            } else {
                before[part] = value
            }
            after[part] = to.values[part]
        }
    }

    /// How the parts that still stand as the actions left them stood before: what is to be put back. Nothing for a part the
    /// musician has put back already, nor for a cursor that only went along and is elsewhere by now; nil when
    /// one is neither, as taking the rest back would undo the musician's own. The cursor goes back with a place that does.
    func toPutBack(_ now: [PolkaActPart: PolkaActValue]) -> [PolkaActPart: PolkaActValue]? {
        guard !broken else { return nil }
        var back: [PolkaActPart: PolkaActValue] = [:]
        for (part, value) in before {
            guard let left = after[part], let here = now[part], !value.isSame(left), !value.isSame(here) else { continue }
            if left.stands(here) {
                back[part] = value
            } else if part != .cursor || (cursorAsked && !movesPlace) {
                return nil
            }
        }
        if back[.place] != nil { back[.cursor] = nil }
        return back
    }

    private var movesPlace: Bool {
        guard let from = before[.place], let to = after[.place] else { return false }
        return from != to
    }
}

/// How the parts asked about stand, with the cursor.
struct PolkaActNow {
    let values: [PolkaActPart: PolkaActValue]
    let cursor: Double
}
