import Foundation

/// What the phrases' signs ask of the score they stand on: its page, the piece on it, the selection with the phrases,
/// the words, a place selected and the selection's band drawn again. ScoreController, the composition root, is it.
@MainActor
protocol PhraseSignsScore: AnyObject {
    /// The score's page, the one way to its functions (`PageCommand`).
    var scorePage: ScorePage { get }
    /// The piece on the pages; nil while none is.
    var piece: OpenPiece? { get }
    /// The selection and the musician's phrases with their Undo (SelectionModel owns them).
    var selectionModel: SelectionModel { get }
    /// The words the page draws beside its marks.
    var text: UIText { get }
    /// Selects a passage through music-core; `replaces` for a new selection in place of the one there was.
    func select(_ start: Double, _ end: Double, gesture: String?, step: Bool, replaces: Bool) async
    /// Draws the band over the selection, with the own phrase it is or is a part of.
    func showSelection() async
}

/// The signs of the musician's own phrases on the sheet and their edits there (kit «Полка», «Знак своей фразы» and
/// «Части фразы», canvas B-17, F-11; decision record 0043): at each phrase's start its number by hand with its name, at
/// its end a breath comma, at a part's boundary a short stroke and, on the chosen phrase alone, its parts' letters,
/// which the page draws (`phraseMarks`, `Scripts/score/ipad-page/page-phrases.ts`) with what a screen reader says of
/// each. A tap on a number selects its whole phrase, a tap on a letter its part, each a new place in place of the one
/// there was; the signs themselves never change the selection. They stand only on the piece's working notes, where
/// they are edited: none on a draft's view or other Notes shown over the piece (`OpenPiece.shownOnly`). While the
/// pencil's boundary tool is on (`tool`) the page shows the boundaries instead: a tap sets a boundary or takes away the
/// one there and a boundary dragged moves (music-core snaps it); the piece's end, which the page is told with the
/// signs, is its last stop: a boundary there closes the last phrase. «Разделить здесь» divides a phrase into parts;
/// «Назвать» names a phrase or a part. Each edit is one step of the phrases' own Undo and Redo (SelectionModel's),
/// never ⌘Z's (Andrei, 2026-11-20). The phrases themselves are SelectionModel's; this owns the tool and the bars'
/// names the signs are told with, draws and asks. Not here: what the piece screen says of an edit (PolkaPiecePhrases).
@MainActor
final class PhraseSignsModel: ObservableObject {
    /// The score the signs stand on; set once by it.
    weak var score: PhraseSignsScore?
    /// The pencil's boundary tool on (kit «Полка», canvas B-17): the page shows the phrases' boundaries to tap and drag,
    /// and takes every tap on the notes for them. The piece screen's pencil turns it on and off; the signs are drawn
    /// again as it changes.
    @Published var tool = false {
        didSet {
            if tool != oldValue { Task { await draw() } }
        }
    }
    /// A boundary edited on the page with the pencil's tool (`editBoundary`): the edit made and the phrases before it,
    /// for the screen to tell.
    var boundaryEdited: (@MainActor (PhraseBoundaryEdit, PiecePhrases?) -> Void)?
    /// The piece's beats with their bar and beat (`setBarBeats`): the signs name their bars by them.
    private(set) var barBeats = BarBeats()

    // MARK: - The signs

    /// The signs for the page: each phrase's number, start, end and name with its label («Фраза 2, такты 5–8»), its
    /// parts with their letters and labels; `end`, where the piece ends (`PiecePhrases.pieceEnd`); with the boundary
    /// tool on, `tool`, the bars' starts with their printed numbers (a dragged boundary's words) and a boundary's
    /// label; none on a view only shown.
    var marks: [String: Any] {
        guard let score else { return ["phrases": [[String: Any]]()] }
        let text = score.text
        let phrases = score.piece?.shownOnly == false ? score.selectionModel.phrases : nil
        let numbers = (phrases?.units ?? []).map { unit -> [String: Any] in
            var mark: [String: Any] = ["number": unit.number, "tick": unit.onset, "end": unit.end,
                                       "label": PhrasePlace(unit: unit).spoken(in: barBeats, text)]
            if !unit.name.isEmpty { mark["name"] = unit.name }
            if !unit.parts.isEmpty {
                mark["parts"] = unit.parts.map { part -> [String: Any] in
                    ["index": part.index, "letter": part.letter, "tick": part.onset,
                     "label": PhrasePlace(unit: unit, part: part).spoken(in: barBeats, text)]
                }
            }
            return mark
        }
        var drawn: [String: Any] = ["phrases": numbers]
        if let end = phrases?.pieceEnd { drawn["end"] = end }
        guard tool else { return drawn }
        drawn.merge(["tool": true, "bars": Self.barStarts(barBeats), "boundary": text["polkaPiece.pencil.boundary"]]) { $1 }
        if let pickup = barBeats.pickupBeat { drawn["pickupBeat"] = pickup }
        return drawn
    }

    /// Each bar's start with its printed number, in time order: the first beat the piece's beats hold of each bar.
    nonisolated static func barStarts(_ beats: BarBeats) -> [[String: Any]] {
        var starts: [[String: Any]] = []
        var last: Int?
        for mark in beats.marks where mark.place.bar != last {
            starts.append(["at": mark.at, "bar": mark.place.bar])
            last = mark.place.bar
        }
        return starts
    }

    /// The piece's beats with their bar and beat, handed in once the sound has loaded: the signs' labels and a dragged
    /// boundary's words name the bars by them, so the signs are drawn again with them when they change.
    func setBarBeats(_ places: BarBeats) {
        guard places != barBeats else { return }
        barBeats = places
        Task { await draw() }
    }

    /// The signs drawn as the phrases are now, and the selection's band with the phrase it is or is a part of (whose
    /// letters show); the selection itself stays as it is.
    func draw() async {
        guard let score else { return }
        await score.scorePage.send(.phraseMarks, marks)
        await score.showSelection()
    }

    /// Where «Разделить здесь» would set a part's boundary, shown dashed on the sheet; nil takes the line away.
    func showSplit(at tick: Double?) {
        guard let score else { return }
        Task { await score.scorePage.send(.phraseSplit, ["tick": tick.map { $0 as Any } ?? NSNull()]) }
    }

    // MARK: - What the page reports

    /// A sign touched on the page: a phrase's number or a part's letter selects it, a tap or a drag of the pencil's
    /// boundary tool edits a boundary. True for an event of the signs, false for any other.
    func tapped(_ event: PageEvent) -> Bool {
        switch event {
        case .phraseMark(let number):
            pickPhrase(number)
        case let .partMark(phrase, part):
            pickPart(part, of: phrase)
        case let .phraseBoundary(at, remove):
            editBoundary(remove ? .remove(at) : .set(at))
        case let .phraseMoved(from, to):
            editBoundary(.move(from: from, to: to))
        default:
            return false
        }
        return true
    }

    /// A phrase's number tapped: the whole phrase, its selectable span, selected in place of the selection there was.
    func pickPhrase(_ number: Int) {
        pick(score?.selectionModel.phrases?.place(phrase: number, part: nil))
    }

    /// A part's letter tapped: the part of phrase `number` at `index`, selected in place of the selection there was.
    func pickPart(_ index: Int, of number: Int) {
        pick(score?.selectionModel.phrases?.place(phrase: number, part: index))
    }

    /// An own phrase or part chosen as the place, a new place in place of the one there was.
    func pick(_ place: PhrasePlace?) {
        guard let score, let span = place?.span else { return }
        Task { await score.select(span.lowerBound, span.upperBound, gesture: nil, step: true, replaces: true) }
    }

    /// «Вся фраза» in the selection menu: a selection inside a phrase taken out to the whole phrase, one step of its history.
    func selectWholePhrase() {
        guard let score, let unit = score.selectionModel.phrases?.unit(enclosing: score.selectionModel.selection) else { return }
        Task { await score.select(unit.selectableOnset, unit.selectableEnd, gesture: nil, step: true, replaces: false) }
    }

    // MARK: - Edits

    /// A tap or a drag of the pencil's boundary tool on the page: the boundary set, taken away or moved through
    /// music-core, then told (`boundaryEdited`) unless it was refused. Changes the phrases and their Undo.
    func editBoundary(_ edit: PhraseBoundaryEdit) {
        Task {
            let before = score?.selectionModel.phrases
            guard await editPhrases(edit.request) else { return }
            boundaryEdited?(edit, before)
        }
    }

    /// «Начать фразу здесь»: a boundary at the selection's first note, where the phrase before ends and the next starts.
    func startPhrase() {
        guard let selection = score?.selectionModel.selection else { return }
        Task { await editPhrases("{\"start\": \(Int(selection.onset))}") }
    }

    /// An edit of the phrases through music-core (`phrases.edit`), the signs drawn again after it, also when it was
    /// refused (a boundary the page lifted stands where it is). Returns false when music-core refused it.
    /// Changes the phrases and their Undo.
    @discardableResult
    func editPhrases(_ request: String) async -> Bool {
        guard let score, let piece = score.piece else { return false }
        let done = await score.selectionModel.editPhrases(in: piece.id, request)
        await draw()
        return done
    }

    /// Undo (`redo` false) or Redo of the last edit of the phrases; the signs drawn again as they are then. Returns
    /// false with no step, or when music-core refused it.
    @discardableResult
    func stepPhraseEdit(redo: Bool) async -> Bool {
        guard let score, let piece = score.piece else { return false }
        let done = await score.selectionModel.stepPhrases(in: piece.id, redo: redo)
        await draw()
        return done
    }
}
