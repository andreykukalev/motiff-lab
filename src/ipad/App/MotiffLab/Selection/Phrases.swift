import Foundation

/// The musician's own phrases of a piece (facade `phrases`, decision record 0043): the unit of work. A piece has none
/// until the musician sets them. Each start is marked on the score (PhraseSignsModel.swift), and a
/// selection that is one exactly is named by it.
struct PiecePhrases: Equatable, Sendable {
    var units: [PhraseUnit]
    /// The sections of the form read over the phrases, A, B, A′…, each with its letter at its start on the score.
    var sections: [FormSection]
    /// What the project keeps of the phrases now, and before the edit that answered them: one step of their Undo.
    var state: PhraseState
    var previous: PhraseState?
    /// Where the bookmarks stand after the edit, and stood before it.
    var bookmarks: [BookmarkPlace]
    var previousBookmarks: [BookmarkPlace]
    /// The rest of the piece after the last phrase, as music-core answers it (brief 4.3.11, 4.3.18; Andrei's answer
    /// of 22.12): no phrase, as the music between two of them is none, so it has no number and no arrow goes into it; nil
    /// once the last phrase ends where the piece does.
    var unmarked: Range<Double>?

    /// The phrases music-core answers (`PhrasesAnswer`, music-core's `OwnPhrasesAnswer`).
    init(_ answer: PhrasesAnswer) {
        units = answer.phrases.map(PhraseUnit.init)
        sections = answer.sections.map(FormSection.init)
        state = answer.state
        previous = answer.previous
        bookmarks = answer.bookmarks ?? []
        previousBookmarks = answer.previousBookmarks ?? []
        unmarked = answer.unmarked.map { $0.onset..<$0.end }
    }

    /// Where the piece ends: where the unmarked rest does, else where the last phrase is closed; nil for a piece with
    /// no notes.
    var pieceEnd: Double? { unmarked?.upperBound ?? units.last?.end }

    /// The phrases in a facade answer's text (`phrases`, `phrases.edit`), for the calls not yet made through `PieceCore`; nil
    /// for a refusal or an answer that cannot be read.
    init?(answer: String) {
        guard let answer = FacadeAnswer.decode(PhrasesAnswer.self, answer, of: "phrases") else { return nil }
        self.init(answer)
    }

    /// Where the phrases start that begin where none ends: a start with music no phrase holds before it.
    static func freeStarts(_ units: [PhraseUnit]) -> [Double] {
        let ends = Set(units.map(\.end))
        return units.map(\.onset).filter { $0 > 0 && !ends.contains($0) }
    }

    /// The phrase whose own the boundary at `tick` is: no other starts or ends there; nil for one two phrases share, or a part's.
    func alone(at tick: Double) -> PhraseUnit? {
        let beside = units.filter { $0.onset == tick || $0.end == tick }
        return beside.count == 1 ? beside.first : nil
    }

    /// The unit with this number, from 1.
    func unit(_ number: Int) -> PhraseUnit? {
        units.first { $0.number == number }
    }

    /// A chosen place as far as the piece goes, as music-core reads it: its last bar chosen whole may end after the last
    /// note, where the piece and a phrase made of that bar end.
    func inPiece(_ place: Range<Double>) -> Range<Double> {
        guard let end = pieceEnd, place.lowerBound < end, place.upperBound > end else { return place }
        return place.lowerBound..<end
    }

    /// The phrase a selection is exactly, its selectable span (the phrases spec, decision 1); nil for any other passage.
    func unit(selected selection: ScoreSelection?) -> PhraseUnit? {
        guard let place = selection.map({ inPiece($0.onset..<$0.end) }) else { return nil }
        return units.first { $0.selectableOnset == place.lowerBound && $0.selectableEnd == place.upperBound }
    }

    /// The phrase that holds this tick.
    func unit(at tick: Double) -> PhraseUnit? {
        units.first { $0.onset <= tick && tick < $0.end }
    }

    /// Whether a boundary asked at `tick` makes two phrases of one, as music-core sets it at the first note from there on
    /// (`onsets`, in any order): inside a phrase, past its first note and not past its last.
    func divides(at tick: Double, onsets: some Sequence<Double>) -> Bool {
        guard let phrase = unit(at: tick), phrase.onset < tick else { return false }
        return onsets.contains { tick <= $0 && $0 < phrase.end }
    }

    /// The phrase a selection lies inside without being it exactly, which «Вся фраза» selects (the phrases spec, decision 5,
    /// from option C); nil for a phrase selected exactly or a passage across a boundary.
    func unit(enclosing selection: ScoreSelection?) -> PhraseUnit? {
        guard let selection, unit(selected: selection) == nil, let holding = unit(at: selection.onset), inPiece(selection.onset..<selection.end).upperBound <= holding.end else {
            return nil
        }
        return holding
    }
}

/// One phrase of the musician's: its number, their name for it, the bars and ticks it covers, the span a tap selects, the
/// bar and beat it starts at, and its parts.
struct PhraseUnit: Equatable, Sendable {
    /// A part of a divided phrase («3а», «3б»): its place in the phrase from 0, its letter, its name ("" for none), its
    /// ticks and the span a tap selects.
    struct Part: Equatable, Sendable {
        var index: Int
        var letter: String
        var name: String
        var onset: Double
        var end: Double
        var selectableOnset: Double
        var selectableEnd: Double
    }

    var number: Int
    /// The musician's name for it; "" for none.
    var name: String
    var firstBar: Int
    var lastBar: Int
    var onset: Double
    var end: Double
    var selectableOnset: Double
    var selectableEnd: Double
    /// The bar and beat of its start, as music-core counts them.
    var startBar: Int
    var startBeat: Int
    /// Its parts in time order; none while it is not divided.
    var parts: [Part]
    /// The letters its parts would have with one more, as music-core counts them («Разделить здесь»).
    var splitLetters: [String]

    /// A phrase music-core answers.
    init(_ phrase: PhrasesAnswer.Phrase) {
        number = phrase.number
        name = phrase.name ?? ""
        firstBar = phrase.firstBar
        lastBar = phrase.lastBar
        onset = phrase.onset
        end = phrase.end
        selectableOnset = phrase.selectable.onset ?? phrase.onset
        selectableEnd = phrase.selectable.end ?? phrase.end
        startBar = phrase.bar
        startBeat = phrase.beat
        parts = phrase.parts.map { part in
            Part(index: part.index, letter: part.letter, name: part.name ?? "", onset: part.onset, end: part.end,
                 selectableOnset: part.selectable.onset ?? part.onset, selectableEnd: part.selectable.end ?? part.end)
        }
        splitLetters = phrase.splitLetters
    }
}

/// The passage selected on the score (facade `select`): where it starts and ends, its bars and its notes.
struct ScoreSelection: Equatable, Sendable {
    /// The most bars a selection holds, as music-core keeps it (`MotifSelection.MaxBars`, which refuses a longer one): what
    /// the shelf's «Добавить такт» grows a place to, and says so past it.
    static let mostBars = 32

    var onset: Double
    var end: Double
    var firstBar: Int
    var lastBar: Int
    var noteIds: [String]
    /// The beat of the first bar it starts on and of the last bar it ends in, as music-core counts them (#349); nil from
    /// a selection made without them (music-core always writes them).
    var firstBeat: Int?
    var lastBeat: Int?
    /// The one selection (v0.6.2, #601, PlaceSelection.swift): the hand it is narrowed to ("right", "left", music-core's
    /// filter), nil for both; and the notes picked (a tap on a note, a box on the roll), nil for a passage.
    var hand: String?
    var picked: [String]?

    init(onset: Double, end: Double, firstBar: Int, lastBar: Int, noteIds: [String] = [], firstBeat: Int? = nil, lastBeat: Int? = nil, hand: String? = nil, picked: [String]? = nil) {
        self.onset = onset
        self.end = end
        self.firstBar = firstBar
        self.lastBar = lastBar
        self.noteIds = noteIds
        self.firstBeat = firstBeat
        self.lastBeat = lastBeat
        self.hand = hand
        self.picked = picked
    }

    /// The selection music-core answers (`SelectionAnswer`, `Answer.Selection`), narrowed to the hand its filter names.
    init(_ answer: SelectionAnswer.Selection) {
        self.init(
            onset: answer.onset, end: answer.end, firstBar: answer.firstBar, lastBar: answer.lastBar, noteIds: answer.noteIds,
            firstBeat: answer.firstBeat, lastBeat: answer.lastBeat, hand: answer.filter.hand
        )
    }
}
