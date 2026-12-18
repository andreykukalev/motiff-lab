import Foundation

/// The recording's wave laid out in rows on its screen (2.0 stage 2; canvas B-145, B-146): the whole recording in rows
/// of whole seconds, each as many as its width holds at the kit's width of a second, so a second is as wide in every
/// row and on either shape of the screen (40 s a row of 1130 points, 26 s one of 754, B-147); or, drawn close, one row
/// that shows a stretch of it from `origin` (`RecordingWaveZoom`). Only the arithmetic of rows, moments and points, in
/// whole milliseconds: the loudness is `RecordingWave`'s, what is drawn PolkaRecordingWaveView's.
struct RecordingWaveRows: Equatable, Sendable {
    /// The recording's length and a row's, in milliseconds.
    let length: Int
    let rowLength: Int
    /// A row's width, in points.
    let width: Double
    /// Where the first row starts, in milliseconds: the recording's start, or the left of the one row drawn close.
    let origin: Int
    /// The rows: all the recording takes, one even before its length is known; one when it is drawn close.
    let count: Int
    /// The one row of the wave drawn close, which shows a stretch of the recording and not all of it.
    let close: Bool

    /// The steps the time is written under a row at, in milliseconds: the smallest that leaves `labelGap` points from
    /// one time to the next. The canvas draws two of them: every ten seconds in the whole recording's rows (B-145) and
    /// every two at B-146's scale; the second and the half second are for the scales closer than B-146 draws (the
    /// track note's question 20); the half minute to the hour for a video's whole sound in one row, whatever its length
    /// (B-152 writes every minute of 6:40 on 856 points). `labelGap` is the kit's measure `wave-label-gap`.
    static let labelSteps = [500, 1000, 2000, 10_000, 30_000, 60_000, 300_000, 600_000, 1_800_000, 3_600_000]
    static let labelGap = Double(PolkaMeasure.waveLabelGap)
    /// How often the screen looks for the row the playing sound has entered, to bring it into view, in seconds.
    static let followEvery = 0.25
    /// A second, in milliseconds: a moment that is a whole one is written without its tenths.
    static let second = 1000

    init(length: Int, width: Double, secondWidth: Double) {
        self.length = max(0, length)
        self.width = max(0, width)
        rowLength = max(1, Int(self.width / max(1, secondWidth))) * 1000
        origin = 0
        count = max(1, (self.length + rowLength - 1) / rowLength)
        close = false
    }

    /// One row that shows `stretch` milliseconds of the recording from `origin` on: the wave drawn close.
    init(length: Int, width: Double, stretch: Int, from origin: Int) {
        self.length = max(0, length)
        self.width = max(0, width)
        rowLength = max(1, stretch)
        self.origin = max(0, origin)
        count = 1
        close = true
    }

    /// Whether the rows still follow the playing sound, at a look for the row it is in (E-recscreen-12). They follow
    /// while its row is in view, and into the next row as the sound enters it; once the musician has scrolled its row
    /// out of view they stay, until that row is in view again. `seen` empty: not known yet, so nothing changes.
    static func follows(_ following: Bool, row: Int, entered: Bool, seen: Set<Int>) -> Bool {
        if seen.isEmpty { return following }
        return following && entered || seen.contains(row)
    }

    /// The stretch of the recording a row holds; the last row's ends with the recording.
    func range(of row: Int) -> Range<Int> {
        let start = origin + row * rowLength
        return start..<max(start, min(length, start + rowLength))
    }

    /// The row a moment is in; the recording's very end is in the last row.
    func row(of moment: Int) -> Int {
        min(count - 1, max(0, moment - origin) / rowLength)
    }

    /// Whether a moment stands in a row, for what is drawn at it (an edge of the segment, the sound's line): in the
    /// rows of the whole recording the row it is in; in the one row drawn close only a moment the row shows.
    func holds(_ moment: Int, in row: Int) -> Bool {
        let start = origin + row * rowLength
        return self.row(of: moment) == row && moment >= start && moment <= start + rowLength
    }

    /// Where a moment stands in a row, in points from the row's left: 0 for one before the row, the row's whole width
    /// for one after it.
    func x(of moment: Int, in row: Int) -> Double {
        Double(min(max(moment - origin - row * rowLength, 0), rowLength)) / Double(rowLength) * width
    }

    /// The part of a row a stretch of the recording covers, in points; nil when the stretch does not reach the row.
    func span(of stretch: Range<Int>, in row: Int) -> Range<Double>? {
        let held = range(of: row)
        guard stretch.lowerBound < held.upperBound, stretch.upperBound > held.lowerBound else { return nil }
        return x(of: stretch.lowerBound, in: row)..<x(of: stretch.upperBound, in: row)
    }

    /// Where a stretch's start and end stand in a row, in points from its left; nil for an edge not in it. A start is in
    /// the row it begins, an end in the row it closes, so a stretch whose end is a row's end closes in that row.
    func edges(of stretch: Range<Int>, in row: Int) -> (start: Double?, end: Double?) {
        let held = range(of: row)
        let start = held.contains(stretch.lowerBound) ? x(of: stretch.lowerBound, in: row) : nil
        let end = stretch.upperBound > held.lowerBound && stretch.upperBound <= held.upperBound ? x(of: stretch.upperBound, in: row) : nil
        return (start, end)
    }

    /// The moment under a touch `x` points from a row's left, kept within the row's stretch.
    func moment(at x: Double, in row: Int) -> Int {
        guard width > 0 else { return range(of: row).lowerBound }
        let held = range(of: row)
        let at = held.lowerBound + Int((min(max(x, 0), width) / width * Double(rowLength)).rounded())
        return min(at, held.upperBound)
    }

    /// The milliseconds a run of `points` along a row covers (a finger's way along it), negative to the left.
    func stretch(of points: Double) -> Int {
        width > 0 ? Int((points / width * Double(rowLength)).rounded()) : 0
    }

    /// How many of a whole row's `columns` bars the row's stretch takes: all but in the last row, which ends with the
    /// recording.
    func bars(in row: Int, of columns: Int) -> Int {
        let held = range(of: row)
        return min(columns, (held.count * columns + rowLength - 1) / rowLength)
    }

    /// How often the time is written under a row, in milliseconds: the first of `labelSteps` wide enough at the row's
    /// scale, else the last.
    var labelEvery: Int {
        Self.labelSteps.first { Double($0) / Double(rowLength) * width >= Self.labelGap } ?? Self.labelSteps[Self.labelSteps.count - 1]
    }

    /// The moments written under a row: the round ones of its stretch, a `labelEvery` apart (0:30, 0:40, 0:50 in a row
    /// from 0:26, B-147), then in the whole recording's rows the row's end, left out where it would stand on the time
    /// before it, less than half a step away. The one row drawn close has only the round ones.
    func labels(of row: Int) -> [Int] {
        let held = range(of: row)
        let step = labelEvery
        let first = (held.lowerBound + step - 1) / step * step
        let moments = first <= held.upperBound ? Array(stride(from: first, through: held.upperBound, by: step)) : []
        guard !close else { return moments }
        if let last = moments.last, held.upperBound - last < step / 2 { return moments }
        return moments + [held.upperBound]
    }

    /// Whether a time written under a row, `width` points wide from `x` (to its left when `trailing`), stays clear of
    /// what the segment draws over the times (`zones`: its handles' rings and its brackets): a time they would cover is
    /// not written (the stage 2 screens check S2, E-recscreen-30).
    static func clear(of zones: [ClosedRange<Double>], from x: Double, width: Double, trailing: Bool) -> Bool {
        let from = trailing ? x - width : x
        return zones.allSatisfy { $0.upperBound <= from || $0.lowerBound >= from + width }
    }
}
