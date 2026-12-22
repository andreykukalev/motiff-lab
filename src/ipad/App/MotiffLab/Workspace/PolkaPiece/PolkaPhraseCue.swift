import SwiftUI

/// What the open strip's right slot offers about the musician's phrases (kit rules, «Знак своей фразы» and «Части
/// фразы»; canvas F-03, F-08, F-10, F-11; Andrei's answer 6 of 21.12). The rule alone, pure (PolkaPhraseCueTests).
enum PolkaPhraseCue: Equatable {
    /// The piece opened: «Продолжить с фразы N» with «С начала» beside it.
    case resume(PhrasePlace)
    /// «Выбрать фразу N», «Выбрать часть 3б».
    case choose(PhrasePlace)
    /// «Разделить здесь»: a part's boundary at the cursor, inside the chosen phrase.
    case split(PhrasePlace, at: Double)

    /// The offer for the `phrases`, the `place` chosen, where the `cursor` stands, why the strip is open and where the
    /// notes last `jumped` from it:
    /// - the piece just opened (the strip held open for it) with a phrase stopped at: go on from it;
    /// - a jump from the strip left the cursor out of sight: the phrase the notes went to, unless it is the place;
    /// - the cursor in a phrase that is not the place, or of which the place is no part: that phrase (E-phrase-cue-1);
    /// - the place is the phrase with the cursor, whole: in the first bar of one of its parts that part, else, past
    ///   the phrase's start, a part's boundary at the cursor (E-phrase-cue-2);
    /// - the place is a part of it: nothing (canvas F-10).
    static func of(phrases: PiecePhrases?, place: Range<Double>?, cursor: Double, opening: PolkaStripOpening?,
                   jumped: Double?, beats: BarBeats) -> PolkaPhraseCue? {
        guard let phrases, !phrases.units.isEmpty else { return nil }
        if opening == .held(.opening), let stopped = phrases.rememberedPlace { return .resume(stopped) }
        let chosen = phrases.place(selected: place)
        if opening == .held(.away), let jumped, let unit = phrases.unit(at: jumped) {
            return chosen == PhrasePlace(unit: unit) ? nil : .choose(PhrasePlace(unit: unit))
        }
        guard let unit = phrases.unit(at: cursor) else { return nil }
        guard let chosen, chosen.unit.number == unit.number else { return .choose(PhrasePlace(unit: unit)) }
        guard chosen.part == nil else { return nil }
        if let part = unit.parts.first(where: { $0.onset <= cursor && cursor < $0.end }), beats.at(cursor)?.bar == beats.at(part.onset)?.bar {
            return .choose(PhrasePlace(unit: unit, part: part))
        }
        return cursor > unit.onset ? .split(chosen, at: cursor) : nil
    }

    /// What «Разделить здесь» would make of `place` at `tick`, each new part by its letter and its bars: «станет 5а
    /// 20–21 и 5б 22–23», a part of one bar «5б 22.». A phrase already divided has the part with the tick divided,
    /// the letters after it moving on.
    /// The letters are music-core's, answered with the phrase (`PhraseUnit.splitLetters`); nil before the beats are read.
    /// `spoken`: the bars in words, for VoiceOver («станет 5а такты 20–21 и 5б такт 22»).
    static func splitWords(_ place: PhrasePlace, at tick: Double, beats: BarBeats, text: UIText, spoken: Bool = false) -> String? {
        let divided = place.unit.parts.first { $0.onset <= tick && tick < $0.end }
        let whole = divided.map { $0.onset..<$0.end } ?? (place.unit.onset..<place.unit.end)
        let index = divided?.index ?? 0
        guard whole.lowerBound < tick, tick < whole.upperBound,
              let first = beats.ends(whole.lowerBound..<tick), let second = beats.ends(tick..<whole.upperBound) else { return nil }
        let letters = place.unit.splitLetters
        func part(_ at: Int, _ bars: (first: BarBeat, last: BarBeat)) -> String {
            let letter = at < letters.count ? letters[at] : ""
            // The numbers alone, as the kit writes them after the part's name («5а 20–21», one bar «8.», from the
            // pickup «1а 0.3–2»; `barsSpan`).
            return text.format("polkaPiece.split.part", String(place.unit.number) + letter,
                               spoken ? barsText(bars.first.bar, bars.last.bar, text) : barsSpan(bars.first.bar, bars.last.bar, pickupBeat: beats.pickupBeat))
        }
        return text.format("polkaPiece.split.becomes", part(index, first), part(index + 1, second))
    }

    /// How many parts' boundaries an edit of a phrase's boundary took with it (brief 4.3.19): those of `before` that
    /// `after` has not got, but the `edited` one itself.
    static func partsLost(before: [Int], after: [Int], edited: Int?) -> Int {
        before.filter { $0 != edited && !after.contains($0) }.count
    }
}
