import Foundation

/// What the network's second part says of one note found: how hard it was struck, and its edges more exactly than a frame,
/// 23 milliseconds, tells them (`transcribeFrames` of transkun 2.0.1).
struct TranskunTouch: Equatable {
    static let velocities = 128
    static let edges = 4

    let velocity: Int
    /// How far the note's start and end lie from the middle of its first and last frame, in frames, half of one at most.
    let start: Double
    let end: Double
    /// Whether the start and the end are heard, asked only of a note that touches the window's first or last frame.
    let begins: Bool
    let ends: Bool

    /// `velocity`: how likely each velocity is; `edges`: the two moments, then whether each is heard, as the network scores them.
    init(velocity scores: ArraySlice<Float>, edges: ArraySlice<Float>) {
        let edges = Array(edges)
        velocity = scores.indices.max { scores[$0] < scores[$1] }.map { $0 - scores.startIndex } ?? 0
        start = Self.offset(edges[0])
        end = Self.offset(edges[1])
        begins = edges[2] > 0
        ends = edges[3] > 0
    }

    /// The moment a score stands for: the mean of the continuous Bernoulli distribution it describes, from its middle.
    static func offset(_ score: Float) -> Double {
        let score = Double(score)
        // Near 0 the formula divides nothing by nothing: its limit is a straight line.
        let mean = abs(score) < 1e-3 ? 0.5 + score / 12 : 1 / (1 - exp(-score)) - 1 / score
        return min(0.5, max(-0.5, (mean - 0.5) / 0.99))
    }

    /// The notes of a key as spans of the recording, for a window that begins at `moment`: `notes` by their first and last
    /// frame, each with its touch, in time order.
    static func spans(_ key: Int, _ notes: [(frames: ClosedRange<Int>, touch: TranskunTouch)], from moment: Int) -> [HeardSpan] {
        let lastFrame = Int((Double(TranskunSpectrum.samples) / Double(TranskunSpectrum.hop)).rounded())
        var before = 0.0
        return notes.map { frames, touch in
            let start = max(before, Double(frames.lowerBound) + touch.start)
            let end = max(start, Double(frames.upperBound) + touch.end)
            before = end
            func time(_ frame: Double) -> Int {
                max(0, moment + Int((frame * Double(TranskunSpectrum.hop) * 1000 / Double(TranskunSpectrum.rate)).rounded()))
            }
            let note = HeardNote(key: key, start: time(start), end: time(end), velocity: touch.velocity)
            return HeardSpan(note: note, begins: frames.lowerBound > 0 || touch.begins, ends: frames.upperBound < lastFrame || touch.ends)
        }
    }
}
