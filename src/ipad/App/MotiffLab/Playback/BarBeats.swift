import Foundation

/// The piece's beats with their bar and beat, from music-core's playback score (its beats' "bar" and "beat", v0.5.2): what
/// writes the position as bar.beat, and its bars, by which a stretch of time has its address and an address its time
/// (`BarSpan`). Empty before the score is read, and for an older answer.
struct BarBeats: Equatable, Sendable {
    struct Mark: Equatable, Sendable {
        var at: Double
        var place: BarBeat
    }

    /// A bar as an address needs it: its number, its start and end, the ticks of one beat, and the ticks of its full bar
    /// that come before it starts (`lead`: none but for a pickup).
    struct Bar: Equatable, Sendable {
        var number: Int
        var start: Double
        var end: Double
        var beat: Double
        var lead: Double

        /// The position at `tick`.
        func place(at tick: Double) -> BarBeat {
            let offset = tick - start + lead
            let passed = offset.truncatingRemainder(dividingBy: beat)
            return BarBeat(bar: number, beat: Int(offset / beat) + 1, part: BeatPart.passed(passed, of: beat))
        }

        /// Where a stretch that ends at `tick` ends: on a beat, the last beat inside it; between two beats that position,
        /// but at the bar's own end, which may lie there when the piece ends (E-edge-1).
        func last(before tick: Double) -> BarBeat {
            let offset = min(tick, end) - start + lead
            let passed = tick >= end ? 0 : offset.truncatingRemainder(dividingBy: beat)
            return BarBeat(bar: number, beat: Int((offset / beat).rounded(.up)), part: BeatPart.passed(passed, of: beat))
        }

        /// The tick of a position in this bar.
        func tick(of place: BarBeat) -> Double {
            start - lead + Double(place.beat - 1) * beat + (place.part?.ticks(of: beat) ?? 0)
        }
    }

    /// In time order: every beat, and before them the start of a piece that begins between two beats, in the beat it lies in.
    let marks: [Mark]
    /// The piece's bars, in time order; the last ends with the piece.
    let bars: [Bar]

    /// The beats with the bars music-core told; without them, the bars the beats make, a beat as long as the time to the
    /// next one.
    init(marks: [Mark] = [], bars: [Bar] = []) {
        self.marks = marks
        self.bars = bars.isEmpty ? Self.bars(of: marks) : bars
    }

    /// The piece's stretch of time; nil before the beats are read.
    var whole: Range<Double>? {
        guard let first = bars.first, let last = bars.last, first.start < last.end else { return nil }
        return first.start..<last.end
    }

    /// The piece's last bar, as the beats number it (`SelectionNext`, v1.15 «Дальше»); nil before the beats are read.
    var lastBar: Int? { marks.last?.place.bar }

    /// Where a pickup starts, its beat counted as in its full bar («К Элизе»: 0.3; an eighth before 4/4, the second half
    /// of beat 4: 0.4½), which a stretch from the pickup is written with («0.3–4», `BarSpan.pickup`); nil for a piece with
    /// no pickup and before the beats are read.
    var pickupBeat: BarBeat? {
        bars.first.flatMap { $0.number == 0 ? $0.place(at: $0.start) : nil }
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

    // MARK: - Addresses

    /// The address of a stretch of time: its bars, with the beats it starts and ends at where that is inside a bar («0.3–4.2»,
    /// «4.3–8»). Inside one bar both ends have their beats, unless it is the whole bar. nil before the beats are read.
    func address(of span: Range<Double>) -> BarSpan? {
        let end = max(span.upperBound, span.lowerBound + 1)
        guard let first = bars.last(where: { $0.start <= span.lowerBound }) ?? bars.first,
              let last = bars.last(where: { $0.start < end }), first.number <= last.number else { return nil }
        let starts = span.lowerBound <= first.start, ends = end >= last.end
        let within = first == last && !(starts && ends)
        return BarSpan(bars: first.number...last.number, from: starts && !within ? nil : first.place(at: max(span.lowerBound, first.start)),
                       to: ends && !within ? nil : last.last(before: end), pickup: pickupBeat)
    }

    /// The same for a place whose bars are known (`bars`), which its address is until the beats are read.
    func address(of span: Range<Double>, bars: ClosedRange<Int>) -> BarSpan {
        address(of: span) ?? BarSpan(bars: bars, pickup: pickupBeat)
    }

    /// The address of all that sounds before `tick`, whose end says where a boundary there stands (`BarSpan.afterWords`).
    /// nil before the beats are read.
    func address(before tick: Double) -> BarSpan? {
        bars.first.flatMap { address(of: $0.start..<max(tick, $0.start)) }
    }

    /// The time an address names, the way back from `address(of:)`; bars the piece has not are left out, nil when it has
    /// none of them.
    func ticks(of place: BarSpan) -> Range<Double>? {
        guard let first = bars.first(where: { place.bars.contains($0.number) }),
              let last = bars.last(where: { place.bars.contains($0.number) }) else { return nil }
        let start = max(place.start.map(first.tick(of:)) ?? first.start, first.start)
        let end = min(place.to.map { last.tick(of: $0) + ($0.part == nil ? last.beat : 0) } ?? last.end, last.end)
        return start < end ? start..<end : nil
    }

    /// The stretch of time of whole bars `first` to `last`; nil when the beats hold none of those bars.
    func span(bars: ClosedRange<Int>) -> Range<Double>? {
        ticks(of: BarSpan(bars: bars))
    }

    /// The bars that `marks` alone make.
    private static func bars(of marks: [Mark]) -> [Bar] {
        guard let last = marks.last else { return [] }
        let beat = marks.count > 1 ? last.at - marks[marks.count - 2].at : 480
        let ends: [Double] = marks.dropFirst().map(\.at) + [last.at + beat]
        var bars: [Bar] = []
        for (mark, end) in zip(marks, ends) {
            if bars.last?.number == mark.place.bar {
                bars[bars.count - 1].end = end
            } else {
                let beat = end - mark.at
                bars.append(Bar(number: mark.place.bar, start: mark.at, end: end, beat: beat, lead: Double(mark.place.beat - 1) * beat))
            }
        }
        return bars
    }

    /// The beats of music-core's playback answer, each with its "at", "bar" and "beat"; a beat without its bar and beat is
    /// left out. A pickup that starts between two beats has no beat at its start: its bar's "firstBeat" says where it lies.
    /// The last bar ends where the piece does (`end`).
    static func read(_ beats: [PlaybackAnswer.Beat], bars: [PlaybackAnswer.Bar], end: Double) -> BarBeats {
        var marks = beats.compactMap { beat -> Mark? in
            guard let bar = beat.bar, let number = beat.beat else { return nil }
            return Mark(at: beat.at, place: BarBeat(bar: bar, beat: number))
        }
        if let first = marks.first, let opening = bars.first, opening.onset < first.at, let beat = opening.firstBeat {
            marks.insert(Mark(at: opening.onset, place: BarBeat(bar: opening.number, beat: beat)), at: 0)
        }
        guard !marks.isEmpty else { return BarBeats() }
        let told = zip(bars, bars.dropFirst().map(\.onset) + [end]).map { bar, end -> Bar in
            let full = bar.beatTicks * bar.beatsPerBar
            return Bar(number: bar.number, start: bar.onset, end: end, beat: bar.beatTicks,
                       lead: bar.number == 0 ? max(full - (end - bar.onset), 0) : 0)
        }
        return BarBeats(marks: marks, bars: told)
    }
}
