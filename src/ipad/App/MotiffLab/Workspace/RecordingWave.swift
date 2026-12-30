import Foundation

/// The waveform of a recording (v1.1, finding 29; 2.0 stage 2, canvas B-145 and B-146): how loud the sound is every
/// `window` milliseconds, read on this iPad as hearing it reads it (`RecordingSound.levels(of:every:)`, a block at a time,
/// keeping only the levels) and kept between openings (`RecordingLevelsCache`), drawn in columns over the whole recording
/// or any stretch of it, each as high as its level in decibels (`height(of:)`).
struct RecordingWave: Equatable, Sendable {
    /// The mean size of the 16-bit samples in each window, as `RecordingSound.levels(of:every:)` reads them.
    let levels: [Int]
    /// The milliseconds each level covers.
    let window: Int

    /// VoiceOver's step through the recording, in milliseconds.
    static let step = 5000
    /// The window of the recording's screen, in milliseconds: its closest zoom draws about one bar for each.
    static let fine = 20

    /// The wave's scale in decibels below full scale (kit «Запись: отрезок, курсор, скорость», brief 7.26: drawn in
    /// decibels, so the quiet tails of a piano's pedal show): a level this far down or quieter is a dot, full scale the
    /// row's whole height. The sources give no range: −60 dBFS is this fix's choice, asked of Andrei (E-recscreen-28).
    static let floor = -60.0
    /// The largest size a 16-bit sample has: full scale, 0 dBFS.
    static let fullScale = 32_768.0

    init(levels: [Int], window: Int = 100) {
        self.levels = levels
        self.window = max(1, window)
    }

    /// How high a level stands on the wave, from 0 at `floor` and below (silence too) to 1 at full scale, in a straight
    /// line of decibels: the one conversion of a level to a height. A stretch drawn large keeps its heights.
    static func height(of level: Int) -> Double {
        guard level > 0 else { return 0 }
        let decibels = 20 * log10(Double(level) / fullScale)
        return min(1, max(0, 1 - decibels / floor))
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

    /// The loudness in `count` columns from the start to the end: each its loudest level's height (`height(of:)`), from 0
    /// to 1.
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
            return Self.height(of: levels[first..<last].max() ?? 0)
        }
    }

    /// The wave with each of the sounds shown as one hump (canvas ZV-35): from its start it only falls, so a weaker start that does not show
    /// is under it, and the first levels of the next sound, which a start heard late leaves before it, are not a hump of their own.
    func humped(_ humps: RecordingHumps) -> RecordingWave {
        var shaped = levels
        for hump in humps.all {
            let from = hump.lowerBound / window, to = min(hump.upperBound / window, levels.count)
            guard from < to else { continue }
            let foot = max(from + 1, to - Self.late)
            for index in foot..<max(foot, to) { shaped[index] = min(shaped[index], shaped[foot - 1]) }
            for index in stride(from: to - 2, through: from, by: -1) { shaped[index] = max(shaped[index], shaped[index + 1]) }
        }
        return RecordingWave(levels: shaped, window: window)
    }

    /// How many levels before its heard start a sound may already be rising.
    private static let late = 2
}
