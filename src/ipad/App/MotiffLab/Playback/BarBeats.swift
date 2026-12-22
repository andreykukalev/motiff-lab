import Foundation

/// The piece's beats with their bar and beat, from music-core's playback score (its beats' "bar" and "beat", v0.5.2): what
/// writes the position and the selection's span as bar.beat. Empty before the score is read, and for an older answer.
struct BarBeats: Equatable, Sendable {
    struct Mark: Equatable, Sendable {
        var at: Double
        var place: BarBeat
    }

    /// In time order: every beat, and before them the start of a piece that begins between two beats, in the beat it lies in.
    var marks: [Mark] = []

    /// The piece's last bar, as the beats number it (`SelectionNext`, v1.15 «Дальше»); nil before the beats are read.
    var lastBar: Int? { marks.last?.place.bar }

    /// The beat a pickup starts in, counted as in its full bar («К Элизе»: 3; an eighth before 4/4, the end of beat 4: 4),
    /// which a stretch from the pickup is written with («0.3–4», `barsSpan`); nil for a piece with no pickup and before
    /// the beats are read.
    var pickupBeat: Int? {
        marks.first.flatMap { $0.place.bar == 0 ? $0.place.beat : nil }
    }

    /// The beat a tick lies in: the last beat at or before it, or the first beat before any.
    func at(_ tick: Double) -> BarBeat? {
        var low = 0
        var high = marks.count
        while low < high {
            let middle = (low + high) / 2
            if marks[middle].at <= tick {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low > 0 ? marks[low - 1].place : marks.first?.place
    }

    /// The selection's span: the beat it starts in and the last beat that starts inside it, as "9.1" and "12.3".
    func span(_ selection: Range<Double>) -> (first: String, last: String)? {
        ends(selection).map { ($0.first.text, $0.last.text) }
    }

    /// The stretch of time of bars `first` to `last`: from the first beat of the first to the first beat after the last,
    /// or to the end of the last beat at the piece's end, a beat taken as long as the one before it; nil when the beats hold
    /// none of those bars.
    func span(bars: ClosedRange<Int>) -> Range<Double>? {
        guard let start = marks.firstIndex(where: { bars.contains($0.place.bar) }) else { return nil }
        if let after = marks[start...].firstIndex(where: { $0.place.bar > bars.upperBound }) {
            return marks[start].at..<marks[after].at
        }
        let last = marks[marks.count - 1].at
        let beat = marks.count > 1 ? last - marks[marks.count - 2].at : 480
        return marks[start].at..<(last + beat)
    }

    /// The beat a span starts in and the last beat that starts inside it.
    func ends(_ selection: Range<Double>) -> (first: BarBeat, last: BarBeat)? {
        guard let first = at(selection.lowerBound), let last = at(max(selection.lowerBound, selection.upperBound - 1)) else { return nil }
        return (first, last)
    }

    /// The beats of music-core's playback answer, each with its "at", "bar" and "beat"; a beat without its bar and beat is
    /// left out. A pickup that starts between two beats has no beat at its start: its bar's "firstBeat" says where it lies.
    static func read(_ beats: [PlaybackAnswer.Beat], bars: [PlaybackAnswer.Bar]) -> BarBeats {
        var marks = beats.compactMap { beat -> Mark? in
            guard let bar = beat.bar, let number = beat.beat else { return nil }
            return Mark(at: beat.at, place: BarBeat(bar: bar, beat: number))
        }
        if let first = marks.first, let opening = bars.first, opening.onset < first.at, let beat = opening.firstBeat {
            marks.insert(Mark(at: opening.onset, place: BarBeat(bar: opening.number, beat: beat)), at: 0)
        }
        return BarBeats(marks: marks)
    }
}
