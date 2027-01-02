import Foundation

/// Where «Вернуть» puts the one cursor back after a new place (17.12; kit «Курсор звука, место и что звучит»): the
/// cursor handed to the next change of the place (the assistant's Undo, the palm's touch taken back), and the last tap on the notes,
/// which a double tap's new place goes back before. The way back to the place left (PolkaWayBack) holds one, told the taps by the session; the rule
/// (`cursorBefore`) is pure (PolkaPieceCursorTests).
struct PolkaCursorReturn {
    /// A tap on the notes that moved the cursor: from where, to which beat, when.
    struct TapMove {
        let from: Double
        let beat: Range<Double>
        let at: ContinuousClock.Instant
    }

    /// How long after a tap a new place holding its beat still counts as the double tap it began: the page pairs taps
    /// with a pause of 350 ms at most (selection-places.ts, DOUBLE_TAP_MS), and its answer comes back through music-core.
    static let doubleTapAnswer: Duration = .seconds(1)

    /// «Вернуть» after a new place: the cursor it puts back with the place before, as the next change of the place
    /// arrives (`takeReturning`).
    private var returning: Double?
    /// The last tap on the notes: the cursor before it moved it, the beat tapped and when.
    private var lastTap: TapMove?
    /// Whether the changes of the place since a touch of the sheet began to choose it (`stands`) moved the cursor.
    private(set) var moved = false

    /// A tap on the notes moved the cursor from `from` to `beat`: kept as the first tap of a double tap it may be.
    mutating func tapped(from: Double, beat: Range<Double>, at: ContinuousClock.Instant) {
        lastTap = TapMove(from: from, beat: beat, at: at)
    }

    /// The place changed by a step of the musician's: the tap before it is no double tap's first any more.
    mutating func forgetTap() {
        lastTap = nil
    }

    /// A touch of the sheet begins to choose `place` (nil: not known) while the cursor is at `tick`: where the cursor stood
    /// before it, a double tap's first tap included. `moved` counts from here.
    mutating func stands(before place: Range<Double>?, at tick: Double, now: ContinuousClock.Instant) -> Double {
        let stood = place.map { before($0, standing: tick, now: now) } ?? tick
        moved = stood != tick
        return stood
    }

    /// The place changed with the cursor at `tick` and left it at `to`.
    mutating func placed(from tick: Double, to: Double) {
        moved = moved || tick != to
    }

    /// «Вернуть» pressed: `cursor` goes back with the place before; nil where nothing does.
    mutating func bringBack(to cursor: Double?) {
        returning = cursor
    }

    /// The cursor «Вернуть» puts back, for the change of the place that follows it; given once.
    mutating func takeReturning() -> Double? {
        defer { returning = nil }
        return returning
    }

    /// Where the cursor stood before the musician made the new place `place` (`cursorBefore`, by the last tap).
    func before(_ place: Range<Double>, standing: Double, now: ContinuousClock.Instant) -> Double {
        Self.cursorBefore(place, standing: standing, tap: lastTap, now: now)
    }

    /// Where the cursor stood before the musician made the new place `place`, for «Вернуть»: a double tap's first
    /// tap moves the cursor (the page's, kit «Зоны касания и жесты»), so when the new place holds that tap's beat and came
    /// within `doubleTapAnswer`, the cursor from before the tap; else where it stood as the place changed (`standing`).
    static func cursorBefore(_ place: Range<Double>, standing: Double, tap: TapMove?,
                             now: ContinuousClock.Instant) -> Double {
        guard let tap, now - tap.at <= doubleTapAnswer, place.contains(tap.beat.lowerBound) else { return standing }
        return tap.from
    }
}
