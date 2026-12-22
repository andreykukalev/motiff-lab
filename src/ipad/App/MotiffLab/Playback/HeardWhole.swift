import Foundation

/// Whether a place's notes sounded whole (2.0 stage 3, the trace of the musician's work, brief 4.3.16): told from the
/// positions the player reports, with no state of its own in the player. A pass starts as the sound, playing, is at the
/// place's start, goes on while each report is a little after the one before, and is whole as it comes to the place's
/// end; a pause, a jump of the sound or another place ends it unfinished. The next lap of a repeat is a pass of its own.
struct HeardWhole: Equatable {
    /// How far the sound gets between two reports at most while it plays on, and how near the place's end a pass counts
    /// as there: an eighth note. Further in one report, the musician moved the sound.
    static let reach = 240.0

    /// The place a pass is under way of, nil while none is, and how far the pass has got.
    private var passing: Range<Double>?
    private var at = 0.0

    /// Takes the player's next report: where the sound is, whether the place's own notes play, and the place (nil for
    /// none). True once for each pass, as it comes to the place's end. Changes how far the pass has got.
    mutating func heard(_ tick: Double, playing: Bool, place: Range<Double>?) -> Bool {
        guard playing, let place else {
            passing = nil
            return false
        }
        let playedOn = passing == place && tick >= at && tick - at <= Self.reach
        at = tick
        guard playedOn else {
            let atStart = tick >= place.lowerBound && tick - place.lowerBound <= Self.reach
            passing = atStart ? place : nil
            return false
        }
        guard tick >= place.upperBound - Self.reach else { return false }
        passing = nil
        return true
    }
}
