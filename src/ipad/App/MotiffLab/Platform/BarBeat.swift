import Foundation

/// A place: the bar's printed number (0 for a pickup, as music-core numbers it) and the beat as a selection counts it,
/// by the metre's top number (6/8: 1 to 6; a pickup's beats as in its full bar). This file is the one way the app writes
/// a bar address of its own (kit «Полка», «Такты числами», Andrei 22.12): on the screen numerals alone, the same in every language
/// (`text`, `barsSpan`, `barsList`); for VoiceOver words (`words`, `barsText`), since a synthesiser reads «6.2» as a
/// fraction. What a text says around the address is the screen's own.
/// music-core's sentences come with their bars written (its `BarText`); tests/contracts/bar-text.json holds both to the same.
struct BarBeat: Equatable, Sendable {
    var bar: Int
    var beat: Int

    /// bar.beat, «6.2», a pickup's «0.3»: a position on the screen (the cursor: «курсор 12.1 из 106»).
    var text: String { "\(bar).\(beat)" }

    /// The position for VoiceOver: «такт 7, доля 2», in a pickup «затакт, доля 2».
    func words(_ text: UIText) -> String {
        bar == 0 ? text.format("bars.pickupBeat", String(beat)) : text.format("notes.at", String(bar), String(beat))
    }
}

/// A stretch of bars on the screen: «5–8», one bar «8.», from a pickup «0.3–4» with the beat the pickup starts in
/// (`BarBeats.pickupBeat`), the pickup alone «0.». Where that beat is not known (the library's card, a piece whose
/// beats are not read yet) the pickup is its bar alone, «0–4» (E-captions-1).
func barsSpan(_ first: Int, _ last: Int, pickupBeat: Int?) -> String {
    guard first != last else { return "\(first)." }
    let start = first == 0 ? pickupBeat.map { BarBeat(bar: first, beat: $0).text } : nil
    return "\(start ?? String(first))–\(last)"
}

/// Several bars on the screen, neighbours as one stretch: «1., 3., 5–8».
func barsList(_ bars: [Int], pickupBeat: Int?) -> String {
    var stretches: [ClosedRange<Int>] = []
    for bar in bars.sorted() {
        if let last = stretches.last, bar <= last.upperBound + 1 {
            stretches[stretches.count - 1] = last.lowerBound...max(last.upperBound, bar)
        } else {
            stretches.append(bar...bar)
        }
    }
    return stretches.map { barsSpan($0.lowerBound, $0.upperBound, pickupBeat: pickupBeat) }.joined(separator: ", ")
}

/// A stretch of bars for VoiceOver: «такты 9–12», «такт 9»; a pickup, bar 0, is «затакт», and bars from it «с затакта
/// по такт 3». Never on the screen (`barsSpan`).
func barsText(_ first: Int, _ last: Int, _ text: UIText) -> String {
    if first == 0 {
        return last == 0 ? text["bars.pickup"] : text.format("bars.fromPickup", String(last))
    }
    return first == last ? text.format("bars.one", String(first)) : text.format("bars.range", String(first), String(last))
}
