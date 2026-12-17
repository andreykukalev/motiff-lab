import Foundation

/// The recording's wave laid out in rows on its screen (2.0 stage 2; canvas B-145): the whole recording in rows of whole
/// seconds, each as many as its width holds at the kit's width of a second, so a second is as wide in every row and on
/// either shape of the screen (40 s a row of 1130 points, 26 s one of 754, B-147). Only the arithmetic of rows, moments
/// and points, in whole milliseconds: the loudness is `RecordingWave`'s, what is drawn PolkaRecordingWaveView's.
struct RecordingWaveRows: Equatable, Sendable {
    /// The recording's length and a row's, in milliseconds.
    let length: Int
    let rowLength: Int
    /// A row's width, in points.
    let width: Double

    /// The time is written under a row every ten seconds from the row's start, and at its end (B-145).
    static let labelEvery = 10_000
    /// How often the screen looks for the row the playing sound has entered, to bring it into view, in seconds.
    static let followEvery = 0.25

    init(length: Int, width: Double, secondWidth: Double) {
        self.length = max(0, length)
        self.width = max(0, width)
        rowLength = max(1, Int(self.width / max(1, secondWidth))) * 1000
    }

    /// The rows the recording takes: one even before its length is known.
    var count: Int {
        max(1, (length + rowLength - 1) / rowLength)
    }

    /// The stretch of the recording a row holds; the last row's ends with the recording.
    func range(of row: Int) -> Range<Int> {
        let start = row * rowLength
        return start..<max(start, min(length, start + rowLength))
    }

    /// The row a moment is in; the recording's very end is in the last row.
    func row(of moment: Int) -> Int {
        min(count - 1, max(0, moment) / rowLength)
    }

    /// Where a moment stands in a row, in points from the row's left: 0 for one before the row, the row's whole width
    /// for one after it.
    func x(of moment: Int, in row: Int) -> Double {
        Double(min(max(moment - row * rowLength, 0), rowLength)) / Double(rowLength) * width
    }

    /// The part of a row a stretch of the recording covers, in points; nil when the stretch does not reach the row.
    func span(of stretch: Range<Int>, in row: Int) -> Range<Double>? {
        let held = range(of: row)
        guard stretch.lowerBound < held.upperBound, stretch.upperBound > held.lowerBound else { return nil }
        return x(of: stretch.lowerBound, in: row)..<x(of: stretch.upperBound, in: row)
    }

    /// The moment under a touch `x` points from a row's left, kept within the row's stretch.
    func moment(at x: Double, in row: Int) -> Int {
        guard width > 0 else { return range(of: row).lowerBound }
        let held = range(of: row)
        let at = held.lowerBound + Int((min(max(x, 0), width) / width * Double(rowLength)).rounded())
        return min(at, held.upperBound)
    }

    /// How many of a whole row's `columns` bars the row's stretch takes: all but in the last row, which ends with the
    /// recording.
    func bars(in row: Int, of columns: Int) -> Int {
        let held = range(of: row)
        return min(columns, (held.count * columns + rowLength - 1) / rowLength)
    }

    /// The moments written under a row: every ten seconds from its start, then its end (left out where it would stand
    /// on the label before it, less than half a step away).
    func labels(of row: Int) -> [Int] {
        let held = range(of: row)
        let gap = Self.labelEvery / 2
        var moments = Array(stride(from: held.lowerBound, to: max(held.lowerBound + 1, held.upperBound - gap), by: Self.labelEvery))
        if held.upperBound - (moments.last ?? held.lowerBound) >= gap { moments.append(held.upperBound) }
        return moments
    }
}
