import Accelerate

/// A window's sound as the network Transkun takes it (`MelSpectrum` and `processFramesBatch` of transkun 2.0.1): brought
/// to one loudness, cut into frames, each frame's spectrum taken through six windows of different shapes, gathered into
/// bands spaced as the ear hears pitch, and put on a scale of logarithms. It holds what does not change from window to window.
final class TranskunSpectrum {
    static let rate = 44_100
    static let samples = HearingWindows.length / 1000 * rate
    /// The samples from one frame to the next, and those a frame's spectrum is taken of, half of them on each side.
    static let hop = 1_024
    static let width = 4_096
    static let frames = (samples + hop - 1) / hop + 1
    static let bands = 229
    static let shapes = 1 + gaussians.count

    /// The network's own windows beside Hann's: the middle and the width of each bell, as shares of the frame, learnt
    /// with its weights (tools/transkun/convert.py prints them).
    private static let gaussians: [(middle: Double, width: Double)] = [
        (0.3427625298500061, 0.23673050105571747), (0.4463801681995392, 0.30765897035598755), (0.49210235476493835, 0.6513311266899109),
        (0.5828545093536377, 0.336031436920166), (0.720033586025238, 0.22925055027008057),
    ]
    /// The bands' lowest and highest edge in Hz, and the frequencies of a frame's spectrum up to the highest.
    private static let range = (low: 30.0, high: 8_000.0)
    private static let bins = Int(range.high * Double(width) / Double(rate)) + 1
    /// What keeps the logarithm of silence finite; silence is 0 on the network's scale and a power of 1 is 1.
    private static let least: Float = 1e-5

    private static let log2Width = vDSP_Length(width.trailingZeroBitCount)
    private let setup = vDSP_create_fftsetup(log2Width, FFTRadix(kFFTRadix2))
    /// Each shape's `width` factors, one shape after another.
    private let windows = TranskunSpectrum.windowFactors()
    /// The share of each frequency in each band, `bins` rows of `bands`.
    private let shares = TranskunSpectrum.bandShares()

    deinit {
        vDSP_destroy_fftsetup(setup)
    }

    /// The network's input for the window's `samples`: `frames` × `bands` × `shapes` numbers.
    func input(_ sound: [Float]) -> [Float] {
        let laid = Self.levelled(sound)
        let cells = Self.frames * Self.bands
        var input = [Float](repeating: 0, count: cells * Self.shapes)
        var powers = [Float](repeating: 0, count: Self.frames * Self.bins)
        var heard = [Float](repeating: 0, count: cells)
        var logs = heard
        for shape in 0..<Self.shapes {
            takePowers(of: laid, shape, into: &powers)
            vDSP_mmul(powers, 1, shares, 1, &heard, 1, vDSP_Length(Self.frames), vDSP_Length(Self.bands), vDSP_Length(Self.bins))
            var least = Self.least
            vDSP_vsadd(heard, 1, &least, &heard, 1, vDSP_Length(cells))
            var count = Int32(cells)
            vvlogf(&logs, heard, &count)
            var scale = -1 / log(Self.least)
            var one: Float = 1
            input.withUnsafeMutableBufferPointer { input in
                vDSP_vsmsa(logs, 1, &scale, &one, input.baseAddress! + shape, vDSP_Stride(Self.shapes), vDSP_Length(cells))
            }
        }
        return input
    }

    /// The power of each frequency of each frame through one shape, `frames` rows of `bins`.
    private func takePowers(of laid: [Float], _ shape: Int, into powers: inout [Float]) {
        guard let setup else { return }
        let half = Self.width / 2
        // The transform gives twice each frequency, and the network was taught with one divided by the frame's root.
        var scale = 1 / Float(4 * Self.width)
        var frame = [Float](repeating: 0, count: Self.width)
        var power = [Float](repeating: 0, count: half)
        withUnsafeTemporaryAllocation(of: Float.self, capacity: Self.width) { parts in
            var split = DSPSplitComplex(realp: parts.baseAddress!, imagp: parts.baseAddress! + half)
            for row in 0..<Self.frames {
                laid.withUnsafeBufferPointer { laid in
                    windows.withUnsafeBufferPointer { windows in
                        vDSP_vmul(laid.baseAddress! + row * Self.hop, 1, windows.baseAddress! + shape * Self.width, 1, &frame, 1, vDSP_Length(Self.width))
                    }
                }
                frame.withUnsafeBytes { bytes in
                    vDSP_ctoz(bytes.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1, vDSP_Length(half))
                }
                vDSP_fft_zrip(setup, &split, 1, Self.log2Width, FFTDirection(kFFTDirection_Forward))
                vDSP_zvmags(&split, 1, &power, 1, vDSP_Length(half))
                powers.withUnsafeMutableBufferPointer { powers in
                    vDSP_vsmul(power, 1, &scale, powers.baseAddress! + row * Self.bins, 1, vDSP_Length(Self.bins))
                }
            }
        }
    }

    /// The sound with silence around it, so that every frame is whole, brought to a middle of 0 and a spread of 1 over
    /// all the frames, where a sample counts once for each frame it lies in.
    private static func levelled(_ sound: [Float]) -> [Float] {
        let before = width / 2
        var laid = [Float](repeating: 0, count: (frames - 1) * hop + width)
        laid.replaceSubrange(before..<(before + min(sound.count, samples)), with: sound.prefix(samples))
        var sum = 0.0
        var squares = 0.0
        laid.withUnsafeBufferPointer { laid in
            for row in 0..<frames {
                var (part, partSquares): (Float, Float) = (0, 0)
                vDSP_sve(laid.baseAddress! + row * hop, 1, &part, vDSP_Length(width))
                vDSP_svesq(laid.baseAddress! + row * hop, 1, &partSquares, vDSP_Length(width))
                sum += Double(part)
                squares += Double(partSquares)
            }
        }
        let count = Double(frames * width)
        let middle = sum / count
        let spread = (max(0, squares - count * middle * middle) / (count - 1)).squareRoot()
        var scale = Float(1 / (spread + 1e-8))
        var shift = -Float(middle) * scale
        var levelled = laid
        vDSP_vsmsa(laid, 1, &scale, &shift, &levelled, 1, vDSP_Length(laid.count))
        return levelled
    }

    private static func windowFactors() -> [Float] {
        let hann = (0..<width).map { Float(0.5 - 0.5 * cos(2 * Double.pi * Double($0) / Double(width))) }
        return gaussians.reduce(into: hann) { factors, bell in
            factors += (0..<width).map { sample in
                let away = (Double(sample) - Double(width) * bell.middle) / (bell.width * Double(width) / 2)
                return Float(exp(-0.5 * away * away))
            }
        }
    }

    /// Triangles side by side on the scale of pitch as the ear hears it (HTK's mel), each from the middle of the band below
    /// to the middle of the band above.
    private static func bandShares() -> [Float] {
        func mel(_ hertz: Double) -> Double { 2_595 * log10(1 + hertz / 700) }
        let (low, high) = (mel(range.low), mel(range.high))
        let edges = (0..<(bands + 2)).map { 700 * (pow(10, (low + (high - low) * Double($0) / Double(bands + 1)) / 2_595) - 1) }
        return (0..<bins).flatMap { bin -> [Float] in
            let hertz = Double(bin) * Double(rate) / Double(width)
            return (0..<bands).map { band in
                let rising = (hertz - edges[band]) / (edges[band + 1] - edges[band])
                let falling = (edges[band + 2] - hertz) / (edges[band + 2] - edges[band + 1])
                return Float(max(0, min(rising, falling)))
            }
        }
    }
}
