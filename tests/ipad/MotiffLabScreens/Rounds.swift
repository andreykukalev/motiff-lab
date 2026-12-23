import Foundation
import XCTest

/// A place of «К Элизе» (♩ = 72 all through) as it plays round, heard through the probe: which round it is, that the
/// sound neither breaks off nor goes back, and how long the rounds take, so a gap or an added bar between them shows.
/// What each note does is music-core's and the player's tests; the ear's part is the musician's on the iPad.
@MainActor
struct Rounds {
    /// How far a place moves in a second at 100 %: 72 quarters a minute, 480 ticks each.
    private static let ticksPerSecond = 72.0 * 480 / 60
    /// The probe may place the sound a little back as the player's next report comes: less than a sixteenth.
    private static let slack = 100
    /// How far the measured rounds may be from the written ones, in seconds: the probe is read again every quarter of a
    /// second and a look at it takes some more.
    private static let accuracy: TimeInterval = 0.8

    let walk: Walk
    let place: Range<Int>

    private func seconds(_ ticks: Int, at percent: Int) -> TimeInterval {
        Double(ticks) / (Self.ticksPerSecond * Double(percent) / 100)
    }

    /// Listens until the place has begun again `count` times and ends just after the last beginning; `look` is asked at
    /// every look with the round (from 1) and how far through it the sound is (0 to 1).
    /// The moments the rounds began, worked out from where the sound stood, are the answer.
    @discardableResult
    func listen(_ count: Int, at percent: Int = 100, look: (Int, Double) -> Void = { _, _ in }) throws -> [Date] {
        var began: [Date] = []
        var last = place.lowerBound
        let limit = Double(count + 1) * seconds(place.count, at: percent) + 15
        try walk.until("the place sounds") { $0.on("playing") }
        let start = Date()
        while began.count < count {
            let round = "round \(began.count + 1) of \(place)"
            guard Date().timeIntervalSince(start) < limit else { throw walk.miss("\(round) did not end in \(Int(limit)) s") }
            guard let probe = walk.probe(), let tick = probe.int("tick") else { continue }
            guard probe.on("playing"), probe.on("loop"), probe.span("sel") == place else {
                throw WalkMiss(what: "\(round): the sound, the repeat or the place did not hold", probe: probe.line)
            }
            if last - tick > place.count / 4 {
                began.append(Date().addingTimeInterval(-seconds(tick - place.lowerBound, at: percent)))
            } else if last - tick > Self.slack {
                throw WalkMiss(what: "\(round): the sound went back from \(last)", probe: probe.line)
            }
            last = tick
            look(began.count + 1, Double(tick - place.lowerBound) / Double(place.count))
        }
        return began
    }

    /// `count` rounds at `percent` of the tempo, one right after another: no gap, no count and no bar added between them.
    func unbroken(_ count: Int, at percent: Int = 100) throws {
        let began = try listen(count, at: percent)
        guard let first = began.first, let last = began.last, count > 1 else { return }
        let written = Double(count - 1) * seconds(place.count, at: percent)
        let heard = last.timeIntervalSince(first)
        guard abs(heard - written) < Self.accuracy else {
            throw walk.miss("\(count - 1) rounds of \(place) at \(percent) % last \(written) s as written, \(heard) s here")
        }
    }

    /// The wait before the first note, in seconds, after a touch at `touch`: about none, or the bar counted.
    func wait(after touch: Date, at percent: Int) throws -> TimeInterval {
        let probe = try walk.until("the place sounds", timeout: 15) { $0.on("playing") && ($0.int("tick") ?? 0) > place.lowerBound }
        return Date().timeIntervalSince(touch) - seconds((probe.int("tick") ?? 0) - place.lowerBound, at: percent)
    }
}
