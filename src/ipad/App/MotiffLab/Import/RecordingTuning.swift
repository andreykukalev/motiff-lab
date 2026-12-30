import Accelerate
import Foundation

/// How far a recording lies from the ordinary tuning, A at 440 Hz («Подстроить», brief 4.13.12; canvas ZV-17): so many cents
/// over or under the nearest key, the same all through it. Read from the clear tones of a few stretches of the sound;
/// where they do not agree (a voice, a gliding string, noise) there is no answer, and nothing is said.
enum RecordingTuning {
    /// The samples a second the sound is read at, those of a stretch, and how many stretches at most.
    static let rate = 11_025
    static let width = 16_384
    static let stretches = 24

    /// How many cents off nobody minds (canvas ZV-17).
    static let fine = 10

    /// Where the tones are looked for, in Hz: under it they are too close to tell, over it a piano's strings run sharp.
    private static let tones = 130.0...1_100.0
    /// The least a tone may be of the loudest in its stretch.
    private static let least: Float = 0.03
    /// The overtones that lie beside the keys, and how near their place a tone must be to be one of them.
    private static let beside = [5.0, 7, 10, 11, 13, 14]
    private static let near = 0.006
    /// How much the tones must agree, 0 to 1, and how many there must be.
    private static let agreement = 0.6
    private static let enough = 12

    /// A tone: its frequency in Hz and how loud it is.
    struct Tone: Equatable {
        let hertz: Double
        let loud: Float
    }

    /// Cents over (above 0) or under the keys, −50 to 50, of the recording at `url`, `milliseconds` long; nil when it
    /// cannot be told. Reads the file: off the main thread.
    static func cents(of url: URL, milliseconds: Int) -> Int? {
        let length = width * 1000 / rate + 1
        let count = min(stretches, max(1, milliseconds / length))
        let step = max(0, milliseconds - length) / max(1, count - 1)
        let tones = (0..<count).flatMap { stretch -> [Tone] in
            guard !Task.isCancelled else { return [] }
            let start = stretch * step
            return (try? WindowSound.read(start..<(start + length), of: url, rate: rate)).map { Self.tones(in: Array($0.prefix(width))) } ?? []
        }
        return cents(of: tones)
    }

    /// What the tones agree on: the middle of how far each lies from its key, going round at half a key, the loud ones
    /// weighing more.
    static func cents(of tones: [Tone]) -> Int? {
        guard tones.count >= enough else { return nil }
        let weighed = tones.map { tone in
            let keys = 12 * log2(tone.hertz / 440)
            return (turn: 2 * Double.pi * (keys - keys.rounded()), weight: Double(tone.loud).squareRoot())
        }
        let all = weighed.reduce(0) { $0 + $1.weight }
        let across = weighed.reduce(0) { $0 + $1.weight * cos($1.turn) } / all
        let up = weighed.reduce(0) { $0 + $1.weight * sin($1.turn) } / all
        guard (across * across + up * up).squareRoot() >= agreement else { return nil }
        return Int((atan2(up, across) / (2 * .pi) * 100).rounded())
    }

    /// The clear tones of one stretch, `width` samples.
    static func tones(in sound: [Float]) -> [Tone] {
        let loud = spectrum(of: sound)
        let hertz = Double(rate) / Double(width)
        let looked = Int(27.5 / hertz)..<Int(tones.upperBound / hertz)
        guard let loudest = loud[looked].max(), loudest > 1e-3 else { return [] }
        let found = looked.compactMap { bin -> Tone? in
            let here = loud[bin]
            guard here > loudest * least, here >= loud[bin - 1], here > loud[bin + 1], here >= loud[bin - 2], here > loud[bin + 2] else { return nil }
            // The top of the bell through the three, on the scale of logarithms, where a Hann window's is one.
            let (left, top, right) = (log(Double(max(loud[bin - 1], 1e-9))), log(Double(here)), log(Double(max(loud[bin + 1], 1e-9))))
            let shift = 0.5 * (left - right) / (left - 2 * top + right)
            return Tone(hertz: (Double(bin) + shift) * hertz, loud: here)
        }
        return found.filter { tone in
            tones.contains(tone.hertz) && !found.contains { under in
                under.loud > tone.loud / 4 && beside.contains { abs(tone.hertz / under.hertz / $0 - 1) < near }
            }
        }
    }

    /// How loud each frequency is, a tone as loud as 1 giving about 1: the Fourier transform of the stretch under a Hann
    /// window.
    private static func spectrum(of sound: [Float]) -> [Float] {
        let half = width / 2
        let bits = vDSP_Length(width.trailingZeroBitCount)
        var loud = [Float](repeating: 0, count: half)
        guard sound.count == width, let setup = vDSP_create_fftsetup(bits, FFTRadix(kFFTRadix2)) else { return loud }
        defer { vDSP_destroy_fftsetup(setup) }
        let bell = sound.enumerated().map { $1 * Float(0.5 - 0.5 * cos(2 * Double.pi * Double($0) / Double(width))) }
        withUnsafeTemporaryAllocation(of: Float.self, capacity: width) { parts in
            var split = DSPSplitComplex(realp: parts.baseAddress!, imagp: parts.baseAddress! + half)
            bell.withUnsafeBytes { vDSP_ctoz($0.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1, vDSP_Length(half)) }
            vDSP_fft_zrip(setup, &split, 1, bits, FFTDirection(kFFTDirection_Forward))
            vDSP_zvabs(&split, 1, &loud, 1, vDSP_Length(half))
        }
        return loud.map { $0 * 2 / Float(width) }
    }
}
