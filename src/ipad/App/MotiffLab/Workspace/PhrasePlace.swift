import Foundation

/// One of the musician's own phrases whole, or one part of it (music-core's `OwnPlace`): what a number or a letter on
/// the sheet selects, what the shelf names («тема», «Фраза 2», «Часть 3б»), what «Выбрать фразу» and «Назвать»
/// name (kit «Полка», «Знак своей фразы» and «Части фразы»; brief 4.3.9, 4.3.19).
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

    /// Its address, «4.3–8», as the piece's `beats` tell it; the phrase's bars before they are read.
    func address(in beats: BarBeats) -> BarSpan {
        beats.address(of: ticks, bars: unit.firstBar...max(unit.lastBar, unit.firstBar))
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
    /// else «Фраза 2», «Часть 3б». Its number stays on the map and in what VoiceOver says (`spoken`).
    func title(_ text: UIText) -> String {
        name.isEmpty ? kind(text) : name
    }

    /// What VoiceOver says of its number or letter: «Фраза 1, тема, такты 1–4», «Часть 3б, такты 12–15».
    func spoken(in beats: BarBeats, _ text: UIText) -> String {
        [kind(text), name, address(in: beats).words(text)].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// What a chosen place goes by where it is named, the shelf's block and a panel's row (Andrei's answer 5 of 22.12;
/// canvas F-02, F-10, T-01): the musician's own phrase or part by «Фраза 2», «Часть 3б» over its bars («5–8»); any
/// other place by the name its bookmark was given («трудный поворот», #1440) over them, else by its bars alone («10–13»), which are its name, with nothing under them.
struct PlaceName: Equatable {
    let name: String
    /// Its bars beside its name; "" where the bars are the name.
    let bars: String
    /// An own phrase or part, or a place the musician named: its name is theirs, written in their hand.
    let own: Bool

    /// The name of the place at `address` that is the phrase or part `own` (nil: any other place). `titled`: a phrase
    /// the musician named goes by that name alone («тема», the shelf), else by its number too («Фраза 2», a panel's row).
    /// `named`, the name of any other place, where it has one.
    static func of(_ own: PhrasePlace?, at address: BarSpan, titled: Bool, named: String? = nil, _ text: UIText) -> PlaceName {
        guard let own else { return PlaceName(name: named ?? address.text, bars: named == nil ? "" : address.text, own: named != nil) }
        return PlaceName(name: titled ? own.title(text) : own.kind(text), bars: address.text, own: true)
    }
}

extension ScoreSelection {
    /// Its address, «4.3–8», as the piece's `beats` tell it; its bars alone before they are read.
    func address(in beats: BarBeats) -> BarSpan {
        beats.address(of: onset..<end, bars: firstBar...max(lastBar, firstBar))
    }
}

extension PiecePhrases {
    /// The own phrase or part a place is exactly (a phrase first, as music-core's `Matching`); nil for any other place.
    func place(selected range: Range<Double>?) -> PhrasePlace? {
        range.map(inPiece).flatMap { range in places.first { $0.span == range } }
    }

    /// The own phrase or part that lies from the start of `range` to its end, its whole length also where that is more
    /// than a place may hold (`PhrasePlace.span` is cut then).
    func place(lying range: Range<Double>) -> PhrasePlace? {
        places.first { $0.ticks == range }
    }

    /// The own phrase or part an arrow steps from where the place is `range`: as `place(selected:)`, but the part where
    /// the place is a phrase and its first part at once, both cut to what a place may hold, so the steps go by the parts
    /// and pass none over (E-shelf26-10).
    func place(steppedFrom range: Range<Double>) -> PhrasePlace? {
        let range = inPiece(range)
        return places.last { $0.span == range }
    }

    /// Every phrase, then every part.
    private var places: [PhrasePlace] {
        units.map { PhrasePlace(unit: $0) } + units.flatMap { unit in unit.parts.map { PhrasePlace(unit: unit, part: $0) } }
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
}
