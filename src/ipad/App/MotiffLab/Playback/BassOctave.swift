import Foundation

/// The low notes of a sound an octave higher, for `BassOctaveUnit`: what lies under `edge` is taken out, cut into bands
/// narrow enough to hold one partial each, and put back with each band's phase doubled, so a partial at 55 Hz sounds at
/// 110 as loud as it was; all above stays as it is. So the bass is heard on a small speaker, and nothing of the melody
/// moves. A band so narrow answers late: the low notes swell in some 60 ms, the price of telling two of them apart.
/// Between on and off it crosses over in `crossing` seconds; off, the sound passes through untouched.
/// Made for the audio's own thread: `run` takes no memory and waits for nothing.
final class BassOctave: @unchecked Sendable {
    /// The highest frequency that is moved, in Hz: the G under middle C, about where the left hand's notes end.
    static let edge = 200.0
    static let crossing = 0.03

    /// The lowest band's middle (under the piano's lowest A), how wide a band is each side of its middle and how far
    /// apart the middles are, in Hz.
    private static let lowest = 26.0, halfWidth = 10.0, apart = 6.0
    /// What a band gives so that all together, overlapping, they give a partial as loud as it is.
    private static let share = 2 * apart / (halfWidth * .pi)
    private static let bands = Int((edge - lowest) / apart) + 1
    /// The equal steps of a band's filter.
    private static let steps = 4
    /// How small a band's square is when it counts as silent: 100 dB under the loudest sound.
    private static let silent: Float = 1e-10

    /// Whether the low notes are moved now; set on the main thread, read by the audio's at each block.
    private let asked: BassOctaveSwitch
    private let channels: Int
    /// How much of the moved sound is heard, 0 to 1, and its change with each frame.
    private var heard: Float = 0
    private let crossing: Float
    /// A band's turn with each frame (its middle's, drawn in by its width), and what of the sound its filter takes in.
    private let turns: UnsafeMutablePointer<SIMD2<Float>>
    private let taken: Float
    /// Each channel's bands with the number kept in each step.
    private let held: UnsafeMutablePointer<SIMD2<Float>>
    /// The high part: two equal steps of a filter of the second order (Linkwitz and Riley's), two numbers kept in each.
    private let high: (b0: Float, b1: Float, a1: Float, a2: Float)
    private let kept: UnsafeMutablePointer<SIMD4<Float>>

    init(rate: Double, channels: Int, asked: BassOctaveSwitch) {
        self.asked = asked
        self.channels = channels
        crossing = Float(1 / (Self.crossing * rate))
        let radius = exp(-2 * Double.pi * Self.halfWidth / rate)
        turns = .allocate(capacity: Self.bands)
        for band in 0..<Self.bands {
            let angle = 2 * Double.pi * (Self.lowest + Double(band) * Self.apart) / rate
            (turns + band).initialize(to: SIMD2(Float(radius * cos(angle)), Float(radius * sin(angle))))
        }
        // Twice, for of a sound's partial only half turns the way a band does.
        taken = Float(pow(1 - radius, Double(Self.steps)) * 2 * Self.share)
        held = .allocate(capacity: Self.bands * Self.steps * channels)
        held.initialize(repeating: .zero, count: Self.bands * Self.steps * channels)
        kept = .allocate(capacity: channels)
        kept.initialize(repeating: .zero, count: channels)
        let turn = tan(Double.pi * Self.edge / rate)
        let root = 2.0.squareRoot()
        let scale = 1 / (1 + root * turn + turn * turn)
        high = (Float(scale), Float(-2 * scale), Float(2 * (turn * turn - 1) * scale), Float((1 - root * turn + turn * turn) * scale))
    }

    deinit {
        turns.deallocate()
        held.deallocate()
        kept.deallocate()
    }

    /// The next `frames` of the sound, changed in place, each channel in a buffer of its own.
    func run(_ sound: UnsafeMutableAudioChannels, frames: Int) {
        let goal: Float = asked.on ? 1 : 0
        guard goal > 0 || heard > 0 else { return }
        let from = heard
        let change = goal > from ? crossing : goal < from ? -crossing : 0
        for channel in 0..<min(channels, sound.count) {
            guard let samples = sound[channel] else { continue }
            var high = kept[channel]
            let bands = held + channel * Self.bands * Self.steps
            for frame in 0..<frames {
                let sample = samples[frame]
                let share = min(1, max(0, from + change * Float(frame + 1)))
                samples[frame] = sample + share * (highPart(sample, &high) + moved(sample, bands) - sample)
            }
            kept[channel] = high
        }
        heard = min(1, max(0, from + change * Float(frames)))
        if heard == 0 { clear() }
    }

    /// What of a sample lies over the edge.
    private func highPart(_ sample: Float, _ kept: inout SIMD4<Float>) -> Float {
        let half = high.b0 * sample + kept.x
        kept.x = high.b1 * sample - high.a1 * half + kept.y
        kept.y = high.b0 * sample - high.a2 * half
        let whole = high.b0 * half + kept.z
        kept.z = high.b1 * half - high.a1 * whole + kept.w
        kept.w = high.b0 * half - high.a2 * whole
        return whole
    }

    /// The bands with their phases doubled, together. The last step's turn against the one before it says how far a partial
    /// lies from its band's middle, and so what phase the partial itself has: the bands that share a partial add up.
    private func moved(_ sample: Float, _ held: UnsafeMutablePointer<SIMD2<Float>>) -> Float {
        var together: Float = 0
        for band in 0..<Self.bands {
            let turn = turns[band]
            let steps = held + band * Self.steps
            var through = SIMD2(taken * sample, 0)
            var before = through
            for step in 0..<Self.steps {
                before = through
                through += Self.times(turn, steps[step])
                steps[step] = through
            }
            let size = (through * through).sum()
            // Under this a band is silent, and its numbers would only slow the processor down.
            guard size > Self.silent else { continue }
            var back = Self.times(before, SIMD2(through.x, -through.y))
            back /= max((back * back).sum().squareRoot(), .leastNormalMagnitude)
            // One turn back for each step, and all doubled: `back` to the power of eight.
            back = Self.times(back, back)
            back = Self.times(back, back)
            back = Self.times(back, back)
            together += Self.times(Self.times(through, through), back).x / size.squareRoot()
        }
        return together
    }

    /// The product of two complex numbers.
    @inline(__always)
    private static func times(_ one: SIMD2<Float>, _ other: SIMD2<Float>) -> SIMD2<Float> {
        SIMD2(one.x * other.x - one.y * other.y, one.x * other.y + one.y * other.x)
    }

    private func clear() {
        held.update(repeating: .zero, count: Self.bands * Self.steps * channels)
        kept.update(repeating: .zero, count: channels)
    }
}

/// The buffers of a sound's channels.
typealias UnsafeMutableAudioChannels = UnsafeBufferPointer<UnsafeMutablePointer<Float>?>

/// What the main thread tells the audio's thread of `BassOctave`, without a lock: one byte, written and read whole.
final class BassOctaveSwitch: @unchecked Sendable {
    private let told: UnsafeMutablePointer<Bool>

    init() {
        told = .allocate(capacity: 1)
        told.initialize(to: false)
    }

    deinit {
        told.deallocate()
    }

    var on: Bool {
        get { told.pointee }
        set { told.pointee = newValue }
    }
}
