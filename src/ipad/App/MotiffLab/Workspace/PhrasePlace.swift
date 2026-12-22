import Foundation

/// One of the musician's own phrases whole, or one part of it (music-core's `OwnPlace`): what a number or a letter on
/// the sheet selects, what the shelf names («тема», «Фраза 2», «Часть 3б»), what «Выбрать фразу», «Назвать» and
/// «Продолжить с фразы N» name (kit «Полка», «Знак своей фразы» and «Части фразы»; brief 4.3.9, 4.3.19).
struct PhrasePlace: Equatable, Sendable {
    var unit: PhraseUnit
    /// The part; nil for the phrase whole.
    var part: PhraseUnit.Part?

    /// Where it lies, from its start to its boundary.
    var ticks: Range<Double> { part.map { $0.onset..<$0.end } ?? (unit.onset..<unit.end) }

    /// The span that selects it.
    var span: Range<Double> {
        part.map { $0.selectableOnset..<$0.selectableEnd } ?? (unit.selectableOnset..<unit.selectableEnd)
    }

    /// The musician's name for it; "" for none.
    var name: String { part?.name ?? unit.name }

    /// «2», «3б»: its number, with its letter for a part.
    var number: String { String(unit.number) + (part?.letter ?? "") }

    /// Its bars: the phrase's as music-core counts them, a part's as the piece's `beats` number them (the phrase's before
    /// the beats are read).
    func bars(in beats: BarBeats) -> ClosedRange<Int> {
        guard part != nil, let ends = beats.ends(ticks) else { return unit.firstBar...max(unit.lastBar, unit.firstBar) }
        return ends.first.bar...max(ends.last.bar, ends.first.bar)
    }

    /// «Фраза 2», «Часть 3б»: what it is, without its name.
    func kind(_ text: UIText) -> String {
        Self.kind(number: number, part: part != nil, text)
    }

    /// «Фраза 2» of the phrase `number`, «Часть 3б» of a part's «3б»: the one wording, for a place the app holds whole
    /// and for one it only knows by its number (the library's «Ваше место»).
    static func kind(number: String, part: Bool, _ text: UIText) -> String {
        text.format(part ? "polkaPiece.part" : "polkaPiece.phrase", number)
    }

    /// «Выбрать фразу 2», «Выбрать часть 3б»: the button that makes it the place, wherever it stands.
    func chooseTitle(_ text: UIText) -> String {
        text.format(part == nil ? "polkaPiece.choosePhrase" : "polkaPiece.choosePart", number)
    }

    /// The shelf's name of it: its own name alone, as the musician wrote it («тема»; kit rev 53, canvas PS-02, C-01),
    /// else «Фраза 2», «Часть 3б». Its number stays in the strip and in what VoiceOver says (`spoken`).
    func title(_ text: UIText) -> String {
        name.isEmpty ? kind(text) : name
    }

    /// The open strip's name of it, as the musician's hand writes it: «фраза 5», «часть 3б», or its own name.
    func hand(_ text: UIText) -> String {
        name.isEmpty ? text.format(part == nil ? "polkaPiece.phrase.hand" : "polkaPiece.part.hand", number) : name
    }

    /// What VoiceOver says of its number or letter: «Фраза 1, тема, такты 1–4», «Часть 3б, такты 12–15».
    func spoken(in beats: BarBeats, _ text: UIText) -> String {
        let span = bars(in: beats)
        return [kind(text), name, barsText(span.lowerBound, span.upperBound, text)].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// What a chosen place goes by where it is named, the shelf's block and a panel's row (Andrei's answer 5 of 22.12;
/// canvas F-02, F-10, T-01): the musician's own phrase or part by «Фраза 2», «Часть 3б» over its bars («5–8»); any
/// other place by its bars alone («10–13»), which are its name, with nothing under them.
struct PlaceName: Equatable {
    let name: String
    /// Its bars beside its name; "" where the bars are the name.
    let bars: String
    /// An own phrase or part: its name is the musician's, written in their hand.
    let own: Bool

    /// The name of the place of `bars` that is the phrase or part `own` (nil: any other place); `pickupBeat` writes a
    /// place from the pickup («0.3–4», `barsSpan`). `titled`: a phrase the musician named goes by that name alone
    /// («тема», the shelf), else by its number too («Фраза 2», a panel's row).
    static func of(_ own: PhrasePlace?, bars: ClosedRange<Int>, pickupBeat: Int?, titled: Bool, _ text: UIText) -> PlaceName {
        let span = barsSpan(bars.lowerBound, bars.upperBound, pickupBeat: pickupBeat)
        guard let own else { return PlaceName(name: span, bars: "", own: false) }
        return PlaceName(name: titled ? own.title(text) : own.kind(text), bars: span, own: true)
    }
}

extension PiecePhrases {
    /// The own phrase or part a place is exactly (a phrase first, as music-core's `Matching`); nil for any other place.
    func place(selected range: Range<Double>?) -> PhrasePlace? {
        guard let range else { return nil }
        if let unit = units.first(where: { $0.selectableOnset == range.lowerBound && $0.selectableEnd == range.upperBound }) {
            return PhrasePlace(unit: unit)
        }
        for unit in units {
            if let part = unit.parts.first(where: { $0.selectableOnset == range.lowerBound && $0.selectableEnd == range.upperBound }) {
                return PhrasePlace(unit: unit, part: part)
            }
        }
        return nil
    }

    /// The part of phrase `number` at `index` (from 0), or with no index the phrase whole; nil where there is none.
    func place(phrase number: Int, part index: Int?) -> PhrasePlace? {
        guard let unit = unit(number) else { return nil }
        guard let index else { return PhrasePlace(unit: unit) }
        return unit.parts.first { $0.index == index }.map { PhrasePlace(unit: unit, part: $0) }
    }

    /// The part that holds `tick` where its phrase is divided, else the phrase (music-core's `PlaceAt`); nil where
    /// nothing is marked.
    func place(at tick: Double) -> PhrasePlace? {
        guard let unit = unit(at: tick) else { return nil }
        return PhrasePlace(unit: unit, part: unit.parts.first { $0.onset <= tick && tick < $0.end })
    }

    /// The phrase that holds `tick`, whole also where it is divided; nil where nothing is marked.
    func whole(at tick: Double) -> PhrasePlace? {
        unit(at: tick).map { PhrasePlace(unit: $0) }
    }

    /// The phrase or part the musician stopped at («Продолжить с фразы N»), as the phrases are now; nil for none.
    var rememberedPlace: PhrasePlace? {
        remembered.flatMap { place(phrase: $0.phrase, part: $0.part) }
    }
}
