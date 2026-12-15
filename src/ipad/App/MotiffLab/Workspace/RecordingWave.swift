import Foundation

/// The waveform of a piece that is only its recording (v1.1, finding 29): how loud the sound is every 100 ms, read on this
/// iPad as hearing it reads it (`RecordingSound.levels(of:)`, a block at a time, keeping only the levels), drawn in columns
/// across the screen (`RecordingWaveView`).
struct RecordingWave: Equatable, Sendable {
    let levels: [Int]

    /// VoiceOver's step through the recording, in milliseconds.
    static let step = 5000

    /// The waveform of the sound at `url`, read off the main thread; nil when the iPad cannot read it.
    static func read(_ url: URL) async -> RecordingWave? {
        await Task.detached(priority: .userInitiated) { () -> RecordingWave? in
            guard let levels = RecordingSound.levels(of: url), !levels.isEmpty else { return nil }
            return RecordingWave(levels: levels)
        }.value
    }

    /// The loudness in `count` columns from the start to the end: each its loudest level, as a share of the loudest of all,
    /// from 0 to 1.
    func columns(_ count: Int) -> [Double] {
        guard count > 0, let loudest = levels.max() else { return [] }
        return (0..<count).map { column in
            let first = column * levels.count / count
            let last = min(levels.count, max(first + 1, (column + 1) * levels.count / count))
            return Double(levels[first..<last].max() ?? 0) / Double(max(1, loudest))
        }
    }

    /// The moment under a share of the width, from 0 to 1, within a recording `length` milliseconds long.
    static func moment(at share: Double, length: Int) -> Int {
        Int((min(1, max(0, share)) * Double(length)).rounded())
    }

    /// Where a moment stands as a share of the width, from 0 to 1.
    static func share(of moment: Int, length: Int) -> Double {
        length > 0 ? min(1, max(0, Double(moment) / Double(length))) : 0
    }
}
