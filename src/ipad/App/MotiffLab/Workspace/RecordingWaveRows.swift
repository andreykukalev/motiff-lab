import Foundation

/// The recording's wave laid out in rows on its screen (canvas ZV-01): the whole recording in rows of whole seconds, each as many as its
/// width holds at the width given to a second, so a second is as wide in every row; or one row that shows a stretch of a sound from
/// `origin`, a video's whole sound (B-152) or the loupe's second. Only the arithmetic of rows, moments and points, in whole milliseconds:
/// the loudness is `RecordingWave`'s, the rows' places on the sheet `RecordingWaveLayout`'s.
struct RecordingWaveRows: Equatable, Sendable {
    /// The recording's length and a row's, in milliseconds.
    let length: Int
    let rowLength: Int
    /// A row's width, in points.
    let width: Double
    /// Where the first row starts, in milliseconds: the recording's start, or the left of the one row.
    let origin: Int
    /// The rows: all the recording takes, one even before its length is known.
    let count: Int
    /// The one row, which shows a stretch of the recording and not all of it.
    let close: Bool

    /// The steps the time is written under a row at, in milliseconds. In the one row the smallest that leaves `labelGap` points from one
    /// time to the next (B-152 writes every minute of 6:40 on 856 points); the half minute to the hour are for a video's whole sound,
    /// whatever its length.
    static let labelSteps = [500, 1000, 2000, 5000, 10_000, 20_000, 30_000, 60_000, 300_000, 600_000, 1_800_000, 3_600_000]
    static let labelGap = Double(PolkaMeasure.waveLabelGap)
    static let mostLabels = 7
    /// How often the screen looks for the row the playing sound has entered, to bring it into view, in seconds.
    static let followEvery = 0.25
    /// A row that a whole number of seconds fits exactly has all of them, whatever the division lost.
    private static let whole = 1e-6
    /// A second, in milliseconds: a moment that is a whole one is written without its tenths.
    static let second = 1000

    init(length: Int, width: Double, secondWidth: Double) {
        self.length = max(0, length)
        self.width = max(0, width)
        rowLength = max(1, Int(self.width / max(1, secondWidth) + Self.whole)) * 1000
        origin = 0
        count = max(1, (self.length + rowLength - 1) / rowLength)
        close = false
    }

    /// One row that shows `stretch` milliseconds of the recording from `origin` on: a video's whole sound, the loupe.
    init(length: Int, width: Double, stretch: Int, from origin: Int) {
        self.length = max(0, length)
        self.width = max(0, width)
        rowLength = max(1, stretch)
        self.origin = max(0, origin)
        count = 1
        close = true
    }

    /// One row about a moment, a second `secondWidth` wide, within the recording: the loupe's.
    init(length: Int, width: Double, secondWidth: Double, about moment: Int) {
        let stretch = max(1, Int((width / secondWidth * Double(Self.second)).rounded()))
        self.init(length: length, width: width, stretch: stretch, from: min(max(0, moment - stretch / 2), max(0, length - stretch)))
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
    /// rows of the whole recording the row it is in; in the one row only a moment it shows.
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

    /// How often the time is written under a row, in milliseconds: in the rows of the whole recording the least of `labelSteps` that
    /// writes it `mostLabels` times or fewer (every 2 s in a row of 10, every second in one of 7; canvas ZV-01, ZV-04), in the one row
    /// the first wide enough at its scale; else the last.
    var labelEvery: Int {
        let every = Self.labelSteps.first { step in
            close ? Double(step) / Double(rowLength) * width >= Self.labelGap : rowLength <= step * Self.mostLabels
        }
        return every ?? Self.labelSteps[Self.labelSteps.count - 1]
    }

    /// The moments written under a row: the round ones of its stretch, a `labelEvery` apart; not a row's very end, which the next row
    /// starts with, but in the one row.
    func labels(of row: Int) -> [Int] {
        let held = range(of: row)
        let step = labelEvery
        let first = (held.lowerBound + step - 1) / step * step
        guard first <= held.upperBound else { return [] }
        return stride(from: first, through: held.upperBound, by: step).filter { close || $0 < held.lowerBound + rowLength }
    }

    /// Whether a time written under a row, `width` points wide from `from`, stays clear of
    /// what the segment draws over the times (`zones`: its handles' rings and its brackets): a time they would cover is
    /// not written (the stage 2 screens check S2, E-recscreen-30).
    static func clear(of zones: [ClosedRange<Double>], from: Double, width: Double) -> Bool {
        zones.allSatisfy { $0.upperBound <= from || $0.lowerBound >= from + width }
    }
}
