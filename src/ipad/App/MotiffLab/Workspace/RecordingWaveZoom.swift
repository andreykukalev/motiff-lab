import Foundation

/// The recording's wave drawn close (2.0 stage 2; brief 4.13.10; canvas B-146): one row that shows a stretch of the
/// recording, a second `secondWidth` points wide, about the moment `centre`. No zoom at all is the whole recording in
/// rows (`RecordingWaveRows`, «Вся запись»). Only the arithmetic, in whole milliseconds and points: the buttons' steps,
/// a pinch, a drag along the wave and the following of the sound; the session holds the zoom and the views draw it.
struct RecordingWaveZoom: Equatable, Sendable {
    /// The width of a second, in points.
    let secondWidth: Double
    /// The moment in the middle of the row, in milliseconds; the row stays within the recording whatever it is.
    let centre: Int

    /// The two ends of the zoom, in points a second: the whole recording's rows and the closest, which draws one bar
    /// for each of the wave's fine levels.
    struct Scales: Equatable, Sendable {
        let whole: Double
        let closest: Double

        init(whole: Double, barStep: Double) {
            self.whole = max(1, whole)
            closest = max(self.whole, barStep * 1000 / Double(RecordingWave.fine))
        }
    }

    /// A button's step: twice as close, or half.
    static let step = 2.0
    /// A segment shown close takes three quarters of the row. Canvas B-146: its segment of 13,4 s in the 18 s on the
    /// screen, 0.74. A share, not a dimension, so `tools/polka/kit-measures.json` cannot hold it (the track note's
    /// question 20).
    static let segmentShare = 0.75
    /// Where the sound stands in the row that has just paged on to it, as a share of the row from its left.
    static let pagedShare = 0.1

    // MARK: - What the row shows

    /// The stretch a row `width` points wide shows, in milliseconds.
    func span(width: Double) -> Int {
        max(1, Int((max(0, width) / secondWidth * 1000).rounded()))
    }

    /// The moment at the row's left: the stretch about `centre`, kept within a recording `length` long.
    func start(width: Double, length: Int) -> Int {
        let span = span(width: width)
        return min(max(0, centre - span / 2), max(0, length - span))
    }

    /// The row as the wave's views draw it.
    func rows(width: Double, length: Int) -> RecordingWaveRows {
        RecordingWaveRows(length: length, width: width, stretch: span(width: width), from: start(width: width, length: length))
    }

    /// Whether a moment is in the row.
    func holds(_ moment: Int, width: Double, length: Int) -> Bool {
        let start = start(width: width, length: length)
        return moment >= start && moment <= start + span(width: width)
    }

    /// The whole seconds of the recording on the screen, for «На экране 18 секунд записи»: never more than it has.
    func seconds(width: Double, length: Int) -> Int {
        max(1, Int((Double(min(span(width: width), max(0, length))) / 1000).rounded()))
    }

    // MARK: - The buttons

    /// Whether «Растянуть запись» has a step to take from `zoom` (nil for the whole recording).
    static func canCloser(than zoom: RecordingWaveZoom?, _ scales: Scales) -> Bool {
        (zoom?.secondWidth ?? scales.whole) < scales.closest
    }

    /// «Растянуть запись»: the next step closer, each twice the one before from the whole recording's scale, up to the
    /// closest. From the whole recording a whole segment is shown close at once, with room at either side, when a step
    /// alone would not show it larger; else the row stands about `moment`, where the sound is.
    static func closer(than zoom: RecordingWaveZoom?, segment: Range<Int>?, moment: Int, width: Double, _ scales: Scales) -> RecordingWaveZoom {
        if let zoom {
            return RecordingWaveZoom(secondWidth: stepped(from: zoom.secondWidth, closer: true, scales), centre: zoom.centre)
        }
        let first = stepped(from: scales.whole, closer: true, scales)
        guard let segment, !segment.isEmpty else { return RecordingWaveZoom(secondWidth: first, centre: moment) }
        let fitted = max(0, width) * segmentShare / (Double(segment.count) / 1000)
        return RecordingWaveZoom(secondWidth: min(scales.closest, max(first, fitted)), centre: (segment.lowerBound + segment.upperBound) / 2)
    }

    /// «Показать больше записи»: the step before this one; nil, the whole recording, from the first.
    func farther(_ scales: Scales) -> RecordingWaveZoom? {
        let next = Self.stepped(from: secondWidth, closer: false, scales)
        return next > scales.whole ? RecordingWaveZoom(secondWidth: next, centre: centre) : nil
    }

    /// The buttons' step next to a scale, which a pinch may have left between two: the first above it, or the last
    /// below it (the whole recording's when there is none).
    private static func stepped(from scale: Double, closer: Bool, _ scales: Scales) -> Double {
        var below = scales.whole
        // A hundredth of a point is no step: a scale that is a step, counted another way, is that step.
        while below * step < scale - 0.01, below * step < scales.closest { below *= step }
        guard closer else { return below }
        var above = below
        while above <= scale + 0.01, above < scales.closest { above *= step }
        return min(above, scales.closest)
    }

    // MARK: - The fingers

    /// A pinch: the scale it began at (`from`) times the fingers' spread, kept between the whole recording's scale and
    /// the closest, about the same moment.
    func pinched(from scale: Double, by spread: Double, _ scales: Scales) -> RecordingWaveZoom {
        RecordingWaveZoom(secondWidth: min(scales.closest, max(scales.whole, scale * max(0, spread))), centre: centre)
    }

    /// The pinch ended: at the whole recording's scale the wave is the whole recording in rows again (nil).
    func settled(_ scales: Scales) -> RecordingWaveZoom? {
        secondWidth > scales.whole + 0.01 ? self : nil
    }

    /// A drag along the wave by `points` (to the right shows what is earlier), from where the row stood, within the
    /// recording.
    func dragged(by points: Double, width: Double, length: Int) -> RecordingWaveZoom {
        placed(from: start(width: width, length: length) - Int((points / secondWidth * 1000).rounded()), width: width, length: length)
    }

    /// The row paged on to the sound: where it is `pagedShare` of the row from its left. The same zoom while the sound
    /// is in the row.
    func following(_ heard: Int, width: Double, length: Int) -> RecordingWaveZoom {
        guard !holds(heard, width: width, length: length) else { return self }
        return placed(from: heard - Int(Double(span(width: width)) * Self.pagedShare), width: width, length: length)
    }

    /// Whether the row drawn close follows the playing sound after a look for it (E-recscreen-16): as before the look,
    /// and again once the sound is in the row. Nil under the finger that moves the row (`dragged`): the look changes
    /// nothing and pages nothing, or it would take the row back from under the finger; the drag's end says whether the
    /// row follows on.
    static func follows(_ following: Bool, dragged: Bool, inView: Bool) -> Bool? {
        dragged ? nil : following || inView
    }

    /// The row from a moment on, kept within the recording.
    private func placed(from start: Int, width: Double, length: Int) -> RecordingWaveZoom {
        let span = span(width: width)
        return RecordingWaveZoom(secondWidth: secondWidth, centre: min(max(0, start), max(0, length - span)) + span / 2)
    }
}

extension RecordingSegment {
    /// The tenths of a second past a moment's whole second, for the exact time of an edge, «0:12,4» (B-146).
    static func tenth(of moment: Int) -> Int {
        max(0, moment) % 1000 / 100
    }

    /// A stretch's length in whole seconds and a tenth, from its ends as their exact times write them (`tenth(of:)`):
    /// «0:12,4–0:25,8» is 13 and 4, «13,4 с» (R-01), so the length and the ends add up (the stage 2 screens check, S8).
    static func length(from start: Int, to end: Int) -> (seconds: Int, tenth: Int) {
        let tenths = max(0, max(0, end) / 100 - max(0, start) / 100)
        return (tenths / 10, tenths % 10)
    }

    /// That length as a moment, in milliseconds of whole tenths, for a length written as a time, «1:05,4».
    static func lengthMoment(from start: Int, to end: Int) -> Int {
        let whole = Self.length(from: start, to: end)
        return whole.seconds * 1000 + whole.tenth * 100
    }
}
