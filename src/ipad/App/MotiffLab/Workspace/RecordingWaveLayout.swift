import Foundation

/// The recording's wave as a sheet that scrolls down (kit rules, «Запись: подбор на слух»; canvas ZV-01, ZV-04, ZV-05): its
/// rows (`RecordingWaveRows`) one `record-wave-step` under another in a view `height` high, and what of the recording shows
/// however far it is scrolled. Only the arithmetic: PolkaRecordingSheet scrolls it, PolkaRecordingWaveView draws it.
struct RecordingWaveLayout: Equatable, Sendable {
    let rows: RecordingWaveRows
    /// The view's height, and the whole sheet's.
    let height: Double
    let content: Double
    /// The wave's margin at the left.
    let margin: Double
    /// How much of the view's foot something stands over (the plate of one sound), and how many rows show whole above it.
    let foot: Double
    let whole: Int
    /// The seconds a row opens with.
    private let opens: Int

    private static let step = Double(PolkaRecordMeasure.waveStep)
    private static let top = Double(PolkaRecordMeasure.waveTop)
    /// A row's bars with the times under them.
    private static let row = Double(PolkaRecordMeasure.waveRow + PolkaRecordMeasure.timeGap + PolkaRecordMeasure.time)

    /// The wave in a view `across` wide: as it opens at `closer` 1, 10 seconds a row or, where the screen is narrow, 7; twice as
    /// close at 2. `foot`: what of the height is covered.
    init(length: Int, across: Double, height: Double, closer: Double, foot: Double = 0) {
        let wide = across >= Double(PolkaRecordMeasure.wide)
        margin = Double(wide ? PolkaRecordMeasure.margin
            : across >= Double(PolkaSize.libraryWordMin) ? PolkaRecordMeasure.marginUpright : PolkaRecordMeasure.marginNarrow)
        let width = max(1, across - margin - Double(PolkaRecordMeasure.scrollGap + PolkaSize.touchMin))
        opens = wide ? 10 : 7
        let seconds = Self.seconds(opens: opens, closer: closer, width: width)
        rows = RecordingWaveRows(length: length, width: width, secondWidth: width / Double(seconds))
        self.height = max(0, height)
        self.foot = foot
        whole = max(1, Int((self.height - foot - Self.top - Self.row) / Self.step) + 1)
        content = self.height + Double(max(0, rows.count - whole)) * Self.step
    }

    /// The fewest and the most whole seconds of a row: never closer than the finest bars, never farther than `wave-second-width` a second.
    private static func seconds(opens: Int, closer: Double, width: Double) -> Int {
        let bounds = bounds(width)
        return min(max(Int((Double(opens) / max(closer, .ulpOfOne)).rounded()), bounds.least), bounds.most)
    }

    private static func bounds(_ width: Double) -> (least: Int, most: Int) {
        let least = max(1, Int((width / closest).rounded(.up)))
        return (least, max(least, Int(width / Double(PolkaMeasure.waveSecondWidth))))
    }

    /// The closest scale, in points a second: a bar for each of the wave's fine levels.
    private static let closest = Double(PolkaMeasure.waveCloseBarStep) * Double(RecordingWaveRows.second) / Double(RecordingWave.fine)

    /// A scale kept within what a row this wide can show, for a pinch that went past it.
    func kept(_ closer: Double) -> Double {
        let (least, most) = Self.bounds(rows.width)
        return min(max(closer, Double(opens) / Double(most)), Double(opens) / Double(least))
    }

    /// How many seconds a row holds, and how many it would at another scale.
    var seconds: Int { rows.rowLength / RecordingWaveRows.second }
    func seconds(at closer: Double) -> Int { Self.seconds(opens: opens, closer: closer, width: rows.width) }
    var canCloser: Bool { seconds > Self.bounds(rows.width).least }
    var canFarther: Bool { seconds < Self.bounds(rows.width).most }

    // MARK: - Scrolled down to `offset`

    /// The farthest the sheet scrolls.
    var end: Double { content - height }

    /// The top of a row's bars in the sheet.
    func top(of row: Int) -> Double { Self.top + Double(row) * Self.step }

    /// What the map's frame holds: the rows that show whole, from where the sheet is scrolled to; ends with the recording.
    func shown(at offset: Double) -> Range<Double> {
        let start = min(max(offset, 0) / Self.step * Double(rows.rowLength), lastStart)
        return start..<(Double(rows.length) - lastStart + start)
    }

    /// Where what stands over a stretch goes on the sheet, `width` wide and its top `height` over the bars: over the middle of the
    /// stretch's part in its first row, within the wave. `middle` is that middle, which a plate moved aside still points at.
    func stands(over stretch: Range<Int>, width: Double, height: Double) -> (x: Double, y: Double, middle: Double) {
        let row = rows.row(of: stretch.lowerBound)
        let start = rows.x(of: stretch.lowerBound, in: row)
        let span = rows.span(of: stretch, in: row) ?? start..<start
        let middle = margin + (span.lowerBound + span.upperBound) / 2
        return (min(max(middle - width / 2, 0), max(margin + rows.width - width, 0)), top(of: row) - height, middle)
    }

    /// Where the map's frame starts with its end at the recording's.
    private var lastStart: Double { Double(max(rows.length - whole * rows.rowLength, 0)) }

    /// Where the sheet is scrolled for the map's frame to start at a moment; at its last place the sheet is at its end, past which the last
    /// row, shorter than the others, would not show whole.
    func offset(from moment: Double) -> Double {
        moment >= lastStart ? end : within(moment / Double(rows.rowLength) * Self.step)
    }

    /// Whether the row a moment is in shows whole.
    func shows(_ moment: Int, at offset: Double) -> Bool {
        let top = top(of: rows.row(of: moment))
        return top >= offset && top + Self.row <= offset + height - foot
    }

    /// The sheet with the row of a moment first.
    func offset(showing moment: Int) -> Double {
        within(Double(rows.row(of: moment)) * Self.step)
    }

    /// The moment nearest a point of the view.
    func moment(x: Double, y: Double, at offset: Double) -> Int {
        rows.moment(at: x - margin, in: row(at: y + offset))
    }

    /// The sheet with a point of a moment's row, `into` points under the top of its bars, `y` points down the view.
    func offset(keeping moment: Int, into: Double, at y: Double) -> Double {
        within(top(of: rows.row(of: moment)) + into - y)
    }

    private func row(at y: Double) -> Int {
        min(max(Int(((y - Self.top - Double(PolkaRecordMeasure.waveRow) / 2) / Self.step).rounded()), 0), rows.count - 1)
    }

    private func within(_ offset: Double) -> Double { min(max(offset, 0), end) }
}
