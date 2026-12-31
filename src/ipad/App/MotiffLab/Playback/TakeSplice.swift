import Foundation

/// Makes one sound of the stretches a take is recorded in: every stretch rises from silence and falls to it over `ramp` samples, so a pause,
/// or a microphone taken away and given back, leaves neither a click nor a gap. No sample is added or left out. Pure: the samples in, those
/// to write out; the end of a stretch is held back until it is known whether it is one.
struct TakeSplice {
    /// How long a stretch rises and falls, in seconds: too short to be heard as a fade, long enough for no click.
    static let seconds = 0.01

    private let ramp: Int
    /// The samples of the stretch that have risen already, up to `ramp`.
    private var risen = 0
    private var held: [Float] = []

    init(rate: Double) { ramp = max(Int(rate * Self.seconds), 1) }

    /// The stretch goes on with `samples`; what can be written now.
    mutating func take(_ samples: [Float]) -> [Float] {
        for sample in samples {
            held.append(risen < ramp ? sample * Float(risen) / Float(ramp) : sample)
            if risen < ramp { risen += 1 }
        }
        let ready = max(held.count - ramp, 0)
        defer { held.removeFirst(ready) }
        return Array(held.prefix(ready))
    }

    /// The stretch ends: the rest of it, falling to silence. What is taken next is another stretch.
    mutating func end() -> [Float] {
        defer { (held, risen) = ([], 0) }
        return held.enumerated().map { $1 * Float(held.count - 1 - $0) / Float(ramp) }
    }
}
