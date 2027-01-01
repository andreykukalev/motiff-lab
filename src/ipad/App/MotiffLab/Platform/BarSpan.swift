import Foundation

/// A stretch of the piece as its address names it (kit «Полка», «Такты числами»; Andrei, 23.12: «0.3–4.2», «4.3–8»,
/// «9–15.2»): its bars, and the beats it starts and ends at where that is inside a bar. An end on a beat is the last beat
/// inside the stretch, an end between two beats that position itself (E-edge-1). This is the one way the app writes a
/// stretch of its own: on the screen numerals alone, the same in every language (`text`), for VoiceOver words (`words`);
/// what a text says around the address is the screen's own. `BarBeats` finds the address of a stretch of time and the
/// time of an address. music-core's sentences come with their bars written (its `BarText`); tests/contracts/bar-text.json
/// holds both to the same.
struct BarSpan: Equatable, Sendable {
    var bars: ClosedRange<Int>
    /// Where it starts; nil at the start of its first bar.
    var from: BarBeat?
    /// Where it ends; nil where it ends with its last bar, or with the piece.
    var to: BarBeat?
    /// Where the piece's pickup starts (`BarBeats.pickupBeat`), which a stretch from the pickup is written with, «0.3–4»;
    /// nil where that is not known (a label's place in a piece not on the screen, a piece whose beats are not read yet): «0–4» (E-captions-1).
    var pickup: BarBeat?

    /// Whole bars `first` to `last`, a last one before the first taken as the first.
    init(_ first: Int, _ last: Int, pickup: BarBeat? = nil) {
        self.init(bars: first...max(first, last), pickup: pickup)
    }

    init(bars: ClosedRange<Int>, from: BarBeat? = nil, to: BarBeat? = nil, pickup: BarBeat? = nil) {
        self.bars = bars
        self.from = from
        self.to = to
        self.pickup = pickup
    }

    /// Whether the address is of its bars alone.
    var isWholeBars: Bool { from == nil && to == nil }

    /// Where it is written to start inside a bar: its own beat, or the pickup's.
    var start: BarBeat? { from ?? (bars.lowerBound == 0 ? pickup : nil) }

    /// The one beat it is, whole or from a part of it on; nil for any other stretch.
    private var beat: BarBeat? {
        guard let from, let to, to.part == nil, (from.bar, from.beat) == (to.bar, to.beat) else { return nil }
        return from
    }

    /// On the screen: «5–8», one bar «8.», the pickup alone «0.», from it «0.3–4», inside a bar «4.3–8», one beat «4.2».
    var text: String {
        if isWholeBars, bars.count == 1 { return "\(bars.lowerBound)." }
        if let beat { return beat.text }
        return "\(start?.text ?? String(bars.lowerBound))–\(to?.text ?? String(bars.upperBound))"
    }

    /// The words of `text` by the key `one` for a stretch in one bar, else by `many`, with the address in numerals; one whole bar without its
    /// point: «Такт 22», «Такты 4.3–8».
    func written(_ text: UIText, one: String, many: String) -> String {
        let single = bars.count == 1
        return text.format(single ? one : many, single && isWholeBars ? String(bars.lowerBound) : self.text)
    }

    /// For VoiceOver, never on the screen: «такты 9–12», «такт 9», «затакт», «с затакта по такт 3», «с такта 4, доли 3, по
    /// такт 8», one beat «такт 4, доля 2».
    func words(_ text: UIText) -> String {
        if let beat { return beat.words(text) }
        if isWholeBars, bars.count == 1 { return Self.name(bars.lowerBound, text) }
        if isWholeBars, bars.lowerBound > 0 { return text.format("bars.range", String(bars.lowerBound), String(bars.upperBound)) }
        let first = Self.since(bars.lowerBound, text)
        let last = Self.name(bars.upperBound, text)
        return text.format("bars.stretch", from.map { text.format("bars.sinceBeat", first, $0.counted(text)) } ?? first,
                           to.map { text.format("bars.untilBeat", last, $0.counted(text)) } ?? last)
    }

    /// Where it starts, and where it ends, for VoiceOver: «такт 4, доля 3», at the bar's own start or end «такт 8».
    func firstWords(_ text: UIText) -> String {
        from?.words(text) ?? Self.name(bars.lowerBound, text)
    }

    func lastWords(_ text: UIText) -> String {
        to?.words(text) ?? Self.name(bars.upperBound, text)
    }

    /// Where it ends as what stands after it is told, «после …»: «такта 4, доли 2», at the bar's own end «такта 8», «затакта».
    func afterWords(_ text: UIText) -> String {
        let last = Self.since(bars.upperBound, text)
        return to.map { text.format("bars.afterBeat", last, $0.counted(text)) } ?? last
    }

    /// The bar after «с» and «после»: «такта 4», «затакта».
    private static func since(_ bar: Int, _ text: UIText) -> String {
        bar == 0 ? text["bars.sincePickup"] : text.format("bars.since", String(bar))
    }

    private static func name(_ bar: Int, _ text: UIText) -> String {
        bar == 0 ? text["bars.pickup"] : text.format("bars.one", String(bar))
    }
}

/// Whole bars on the screen (`BarSpan.text`).
func barsSpan(_ first: Int, _ last: Int, pickupBeat: BarBeat?) -> String {
    BarSpan(first, last, pickup: pickupBeat).text
}

/// Several bars on the screen, neighbours as one stretch: «1., 3., 5–8».
func barsList(_ bars: [Int], pickupBeat: BarBeat?) -> String {
    var stretches: [ClosedRange<Int>] = []
    for bar in bars.sorted() {
        if let last = stretches.last, bar <= last.upperBound + 1 {
            stretches[stretches.count - 1] = last.lowerBound...max(last.upperBound, bar)
        } else {
            stretches.append(bar...bar)
        }
    }
    return stretches.map { BarSpan(bars: $0, pickup: pickupBeat).text }.joined(separator: ", ")
}

/// Whole bars for VoiceOver (`BarSpan.words`).
func barsText(_ first: Int, _ last: Int, _ text: UIText) -> String {
    BarSpan(first, last).words(text)
}
