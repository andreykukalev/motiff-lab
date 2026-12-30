import Foundation

/// What the recording's player node plays since its last start (`RecordingPlayer.start`), in frames of the file: from the
/// place to the loop's end and round the loop, or on to the file's end. Pure arithmetic, no sound: the frames the node
/// has played give the place in the file and the laps gone round. It follows the notes' engine
/// (`PlaybackEngine.advancePlaying`): a loop holds the sound only while the place is before the loop's end.
struct RecordingRun: Equatable, Sendable {
    /// The first stretch scheduled: from the place to the loop's end, or to the file's end.
    let first: Range<Int64>
    /// Whether the first stretch ends a lap of the loop; else the file ends there.
    let rounds: Bool
    /// The loop queued behind the first stretch again and again, when the laps follow each other with no pause; nil when
    /// the first stretch is all the node is given (no loop, or a pause between laps).
    let lap: Range<Int64>?

    init(from place: Int64, loop: Range<Int64>?, length: Int64, seamless: Bool) {
        let whole = max(0, length)
        let from = min(max(0, place), whole)
        if let loop = loop?.clamped(to: 0..<whole), !loop.isEmpty, from < loop.upperBound {
            first = from..<loop.upperBound
            rounds = true
            lap = seamless ? loop : nil
        } else {
            first = from..<whole
            rounds = false
            lap = nil
        }
    }

    /// The frame of the file that sounds once `frames` of the run were heard, and the laps gone round by then. Past all
    /// that was scheduled it waits at the first stretch's end.
    func place(after frames: Int64) -> (frame: Int64, laps: Int) {
        let heard = max(0, frames)
        let lead = Int64(first.count)
        if heard < lead { return (first.lowerBound + heard, 0) }
        guard let lap, !lap.isEmpty else { return (first.upperBound, 0) }
        let round = Int64(lap.count)
        return (lap.lowerBound + (heard - lead) % round, 1 + Int((heard - lead) / round))
    }

    /// Where the sound goes on from `at` once the run is stopped (a pause, a change of the pause between laps, a new
    /// route): a lap whose every frame was heard (its silence was playing out) goes on at the `loop`'s start, one lap
    /// more, never past the loop to the file's end while the loop holds (E-recloop-14).
    func goesOn(from at: (frame: Int64, laps: Int), loop: Range<Int64>?) -> (frame: Int64, laps: Int) {
        guard rounds, let loop, !loop.isEmpty, at.frame >= first.upperBound else { return at }
        return (loop.lowerBound, at.laps + 1)
    }

    /// How many laps wait on the node behind the stretch sounding, so that `frames` of sound are always queued and a short
    /// loop never runs dry before its next lap is scheduled; at least two.
    func lapsQueued(ahead frames: Int64) -> Int {
        guard let lap, !lap.isEmpty else { return 0 }
        let round = Int64(lap.count)
        return max(2, Int((max(0, frames) + round - 1) / round))
    }

    /// The frames of a run heard `since` seconds after the node's last render had played `played`: moved on at
    /// `perSecond` frames a second, at most `PositionReport.heardAhead` (the place never runs on once the audio stopped, as
    /// `PositionReport.heard`), less the `latency` seconds of sound still on their way to the ear after the stretch unit and the
    /// `held` frames of the file the unit still holds, whatever the speed (E-recloop-12).
    static func heard(played: Int64, since: Double, latency: Double, held: Int64, perSecond: Double) -> Int64 {
        let moved = (min(max(0, since), PositionReport.heardAhead) - max(0, latency)) * perSecond
        return max(0, Int64((Double(played) + moved).rounded(.down)) - max(0, held))
    }

    /// The least the stretch unit is taken to hold, in seconds of the file, whatever latency it tells.
    static let leastHeld = 0.1

    /// The frames of silence the node plays behind a run's last stretch (a lap a pause follows, or the file's end), for a
    /// file of `rate` frames a second whose stretch unit holds `held` frames: the unit lets out what it holds only while
    /// frames come in, so the stretch's last frame is heard before the silence ends, at any speed (E-recloop-12).
    static func flush(held: Int64, rate: Double) -> Int64 {
        max(held, Int64((leastHeld * rate).rounded(.up)))
    }

    /// The milliseconds the sound waits, once the `flush` frames of silence behind a lap were heard, before the next lap:
    /// the pause between laps counts from the lap's last frame heard (E-recloop-12). The silence went through the
    /// stretch unit at `speed` (a share of the recording's own), and the node tells it heard when what the unit holds
    /// would be out at the recording's own speed: the last frame was heard that much before, in the listener's time.
    static func wait(_ pause: Int, flush: Int64, held: Int64, rate: Double, speed: Double) -> Int {
        guard rate > 0, speed > 0 else { return max(0, pause) }
        let before = (Double(flush - held) / speed + Double(held)) / rate
        return max(0, pause - Int((before * 1000).rounded()))
    }

    /// The frame at a moment of a file of `rate` frames a second.
    static func frame(at milliseconds: Double, rate: Double) -> Int64 {
        Int64((milliseconds * rate / 1000).rounded())
    }

    /// A frame's moment in whole milliseconds; 0 for a file not read yet.
    static func milliseconds(at frame: Int64, rate: Double) -> Int {
        rate > 0 ? Int((Double(frame) * 1000 / rate).rounded()) : 0
    }
}
