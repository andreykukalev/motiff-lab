import Accelerate

/// The notes of one key along a window: of all the ways to lay notes one after another, the one the network scores
/// highest (the best path of a semi-CRF, `ScaledInnerProductIntervalScorer` and `viterbiBackward` of transkun 2.0.1).
enum TranskunPath {
    /// What the network says of a frame of a key: how it ends a note, how it begins one, and what a note within it scores.
    static let half = 256
    static let row = 2 * half + 1

    /// The key's notes in time order, each by its first and last frame; two that follow each other may share a frame.
    /// `scores`: a row of `row` numbers for each frame.
    static func notes(_ scores: [Float]) -> [ClosedRange<Int>] {
        let frames = scores.count / row
        let alone = (0..<frames).map { scores[$0 * row + 2 * half] }
        return best(longer(scores, frames: frames), alone: alone)
    }

    /// The best of the notes scored: `longer` holds, for each first frame, a row with the score a frame of a note's
    /// length brings by its last frame (only those after the first are read); `alone`, the score of a note within one frame.
    static func best(_ longer: [Float], alone: [Float]) -> [ClosedRange<Int>] {
        let frames = alone.count
        guard frames > 0 else { return [] }
        let lengths = (0..<frames).map { Float($0 + 1) }
        // The most the frames from each on can score, and the last frame of the note that begins there, if one does.
        var most = alone.map { max(0, $0) }
        var last = [Int?](repeating: nil, count: frames)
        var scored = [Float](repeating: 0, count: frames)
        for first in stride(from: frames - 2, through: 0, by: -1) {
            let ahead = vDSP_Length(frames - 1 - first)
            var (top, at): (Float, vDSP_Length) = (0, 0)
            longer.withUnsafeBufferPointer { longer in
                most.withUnsafeBufferPointer { most in
                    let next = first + 1
                    vDSP_vma(longer.baseAddress! + first * frames + next, 1, lengths, 1, most.baseAddress! + next, 1, &scored, 1, ahead)
                }
            }
            vDSP_maxvi(scored, 1, &top, &at, ahead)
            if top > most[first + 1] { last[first] = first + 1 + Int(at) }
            most[first] += max(top, most[first + 1])
        }
        var notes: [ClosedRange<Int>] = []
        var frame = 0
        while frame < frames {
            if alone[frame] > 0 { notes.append(frame...frame) }
            if let end = last[frame] { notes.append(frame...end) }
            frame = last[frame] ?? frame + 1
        }
        return notes
    }

    /// The scores of the notes longer than a frame, for one frame of their length: how well each frame that begins a note
    /// goes with each that ends one.
    private static func longer(_ scores: [Float], frames: Int) -> [Float] {
        let size = vDSP_Length(frames)
        let width = vDSP_Length(half)
        var begins = [Float](repeating: 0, count: frames * half)
        var ends = begins
        scores.withUnsafeBufferPointer { scores in
            guard let scores = scores.baseAddress else { return }
            vDSP_mmov(scores, &ends, width, size, vDSP_Length(row), width)
            vDSP_mmov(scores + half, &begins, width, size, vDSP_Length(row), width)
        }
        var turned = ends
        vDSP_mtrans(ends, 1, &turned, 1, width, size)
        var longer = [Float](repeating: 0, count: frames * frames)
        vDSP_mmul(begins, 1, turned, 1, &longer, 1, size, size, width)
        var share = 1 / Float(half).squareRoot()
        vDSP_vsmul(longer, 1, &share, &longer, 1, vDSP_Length(longer.count))
        return longer
    }
}
