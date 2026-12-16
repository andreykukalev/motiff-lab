import Foundation

/// The waveform of a recording (v1.1, finding 29; 2.0 stage 2, canvas B-145 and B-146): how loud the sound is every
/// `window` milliseconds, read on this iPad as hearing it reads it (`RecordingSound.levels(of:every:)`, a block at a time,
/// keeping only the levels) and kept between openings (`RecordingLevelsCache`), drawn in columns over the whole recording
/// or any stretch of it.
struct RecordingWave: Equatable, Sendable {
    let levels: [Int]
    /// The milliseconds each level covers.
    let window: Int
    /// The loudest level of all: every column is a share of it, so a stretch drawn large keeps its heights.
    private let loudest: Int

    /// VoiceOver's step through the recording, in milliseconds.
    static let step = 5000
    /// The window of the recording's screen, in milliseconds: its closest zoom draws about one bar for each.
    static let fine = 20

    init(levels: [Int], window: Int = 100) {
        self.levels = levels
        self.window = max(1, window)
        loudest = levels.max() ?? 0
    }

    /// The waveform of the sound at `url` with a level every `window` milliseconds, off the main thread: as it was kept
    /// in `folder` for this very file, else read from the sound and kept there (with no folder, only read); nil when the
    /// iPad cannot read it.
    static func read(_ url: URL, every window: Int = 100, kept folder: URL? = RecordingLevelsCache.folder) async -> RecordingWave? {
        await Task.detached(priority: .userInitiated) { () -> RecordingWave? in
            if let folder, let kept = RecordingLevelsCache.levels(of: url, every: window, in: folder) {
                return RecordingWave(levels: kept, window: window)
            }
            guard let levels = RecordingSound.levels(of: url, every: window), !levels.isEmpty else { return nil }
            if let folder { RecordingLevelsCache.keep(levels, of: url, every: window, in: folder) }
            return RecordingWave(levels: levels, window: window)
        }.value
    }

    /// The loudness in `count` columns from the start to the end: each its loudest level, as a share of the loudest of all,
    /// from 0 to 1.
    func columns(_ count: Int) -> [Double] {
        columns(count, from: 0, to: levels.count * window)
    }

    /// The loudness of the stretch from one moment to another, in milliseconds, in `count` columns, as `columns(_:)`
    /// gives the whole: what a view draws at any zoom. A column before the recording's start or past its end is 0; with
    /// more columns than levels a level repeats.
    func columns(_ count: Int, from: Int, to: Int) -> [Double] {
        guard count > 0, to > from, !levels.isEmpty else { return [] }
        let span = to - from
        return (0..<count).map { column in
            let start = from + column * span / count
            let end = from + (column + 1) * span / count
            let first = max(0, start) / window
            guard end > 0 || start >= 0, first < levels.count else { return 0 }
            let last = min(levels.count, max(first + 1, end / window))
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
