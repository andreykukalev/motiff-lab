import SwiftUI

/// What the phrases ask of the piece screen's session (PolkaPieceSession is it): the notes' sound, and a notice shown
/// over the notes.
@MainActor
protocol PolkaPhrasesHost: AnyObject {
    /// Whether the notes' sound plays.
    var playing: Bool { get }
    /// Play or pause, as the shelf's Play does.
    func play()
    /// A notice above the shelf, told to VoiceOver.
    func show(_ shown: PolkaSessionNotice)
    func closeNotice()
}

/// The musician's phrases on the piece screen (kit rules, «Знак своей фразы», «Части фразы» and «Лист на пюпитре»;
/// brief 4.3.9, 4.3.11, 4.3.14, 4.3.18, 4.3.19): the place named by the own phrase or part it is, what the open strip
/// offers (PolkaPhraseCue) and does, «Назвать», the pencil's lens with its one tool and its first-open line, the
/// pictures of the phrases' starts, and each edit told with its way back. The phrases, their edits and their Undo are
/// SelectionModel's through the score's signs (PhraseSignsModel); this asks and tells, and owns only what the screen
/// keeps about them: where the strip last jumped, the pencil's line and whether the piece has opened.
@MainActor
final class PolkaPiecePhrases: ObservableObject {
    /// The starts of the phrases in notes as pictures, for the rows of «Фразы» (PolkaExcerptImages): made once each,
    /// drawn by the score's page.
    let excerpts: PolkaExcerptImages
    /// Where the notes last went by a touch of the open strip (`jumped`), for the phrase it offers to choose there
    /// (PolkaPhraseCue); nil before any.
    @Published private(set) var jumpedTo: Double?
    /// The first-open line of the pencil shows (canvas B-01; PolkaPencilHint): once for a piece, until closed.
    @Published private(set) var pencilHint = false
    /// The piece has opened (`pieceOpened`): from now a place that is an own phrase is kept as the one to go on from
    /// (`rememberPlace`).
    private var remembersPlaces = false
    /// The session that plays and tells; set once by it.
    weak var host: PolkaPhrasesHost?
    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private let strip: PolkaStripModel
    private let text: UIText

    init(piece: OpenPiece, score: ScoreController, player: Player, strip: PolkaStripModel, text: UIText) {
        self.piece = piece
        self.score = score
        self.player = player
        self.strip = strip
        self.text = text
        excerpts = PolkaExcerptImages(page: score.scorePage)
    }

    /// What follows an edit made on the sheet with the pencil's tool. Once, from the session's `wire`.
    func wire() {
        score.phraseSigns.boundaryEdited = { [weak self] edit, before in self?.tellBoundary(edit, before: before) }
    }

    /// The piece has opened (the session's `appeared`): a place that is an own phrase is remembered from now, and the
    /// pencil's first-open line is offered. Once.
    func pieceOpened(in defaults: UserDefaults = .standard) {
        remembersPlaces = true
        offerPencilHint(in: defaults)
    }

    /// The own phrase or part the place is exactly; nil for any other place, or none.
    var place: PhrasePlace? {
        let chosen = score.selectionModel.selection.map { $0.onset..<$0.end }
        return score.selectionModel.phrases?.place(selected: chosen)
    }

    /// The own phrase the cursor stands in, whole: what «Выбрать фразу N» chooses where no place is chosen (kit rules
    /// 108, «Стрелки на полке»; brief 4.3.14); nil where the cursor is in none.
    var atCursor: PhrasePlace? {
        score.selectionModel.phrases?.unit(at: player.tick).map { PhrasePlace(unit: $0) }
    }

    /// What the open strip's right slot offers now. While the sound plays the cursor moves, so no boundary is
    /// offered at it (E-phrase-cue-3).
    var cue: PolkaPhraseCue? {
        let offer = PolkaPhraseCue.of(phrases: score.selectionModel.phrases, place: score.selectionModel.selection.map { $0.onset..<$0.end },
                                      cursor: player.tick, opening: strip.opening, jumped: jumpedTo, beats: player.barBeats)
        if host?.playing == true, case .split? = offer { return nil }
        return offer
    }

    /// The chosen place as the shelf's block (`titled`) or a panel's row names it (`PlaceName`, the one rule).
    func words(of chosen: ScoreSelection, titled: Bool) -> PlaceName {
        PlaceName.of(score.selectionModel.phrases?.place(selected: chosen.onset..<chosen.end),
                     bars: chosen.firstBar...max(chosen.lastBar, chosen.firstBar), pickupBeat: player.barBeats.pickupBeat,
                     titled: titled, text)
    }

    // MARK: - Choosing

    /// The notes went to `tick` by a touch of the open strip's track (the session's `jump`): kept for what the strip
    /// offers there.
    func jumped(to tick: Double) {
        if jumpedTo != tick { jumpedTo = tick }
    }

    /// «Выбрать фразу N», «Выбрать часть 3б», «Продолжить с фразы N», a number or a letter for VoiceOver: the phrase or
    /// part becomes the place, a new place as any other. Changes the place.
    func choose(_ place: PhrasePlace) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        score.phraseSigns.pick(place)
    }

    /// A row of «Фразы» touched: the notes go to the phrase or part; the cursor and the place stay. Scrolls the notes.
    func showInNotes(_ place: PhrasePlace) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task { await score.reveal(place.ticks.lowerBound) }
    }

    /// Play of a place that stands beside another (PolkaPlacesCompare): the place it is plays or pauses as Play does;
    /// another becomes the place, a new place as any other, and plays. Changes the place and the sound.
    func listen(_ place: PhrasePlace) {
        guard self.place != place else {
            host?.play()
            return
        }
        Task {
            await score.select(place.span.lowerBound, place.span.upperBound, replaces: true)
            if host?.playing == false { host?.play() }
        }
    }

    /// «С начала»: no place, the cursor and the notes at the piece's start (E-phrase-open-1). Changes the place and
    /// the sound's position, scrolls the notes and closes the strip.
    func fromStart() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        let start = player.barBeats.marks.first?.at ?? 0
        if score.selectionModel.selection != nil { score.clearSelection() }
        player.apply(.place(start))
        strip.take(.chose)
        Task { await score.reveal(start) }
    }

    /// The place is an own phrase or part: kept as the one to go on from next time («Продолжить с фразы N», brief
    /// 4.3.14), once the piece has opened (so the place the resume point brings back does not replace it before it
    /// is offered). No step of the phrases' Undo. Changes the phrases' remembered place.
    func rememberPlace() {
        guard remembersPlaces, let piece = score.piece, let place = self.place,
              score.selectionModel.phrases?.rememberedPlace != place else { return }
        Task { await score.selectionModel.rememberPhrase(in: piece.id, at: place.ticks.lowerBound) }
    }

    // MARK: - Editing

    /// «Разделить здесь»: a part's boundary at `tick` inside `place` (music-core sets it at the first note from
    /// there), told with the way back. Changes the phrases and their Undo.
    func split(_ place: PhrasePlace, at tick: Double) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        let before = score.selectionModel.phrases
        Task {
            guard await score.phraseSigns.editPhrases(facadeRequest(["split": Int(tick)])) else { return }
            tellEdited(text.format("polkaPiece.split.done", String(place.unit.number)), before: before, edited: nil)
        }
    }

    /// «Назвать»: `place` named `name`, "" taking its name away, told with the way back. Changes the phrases and
    /// their Undo.
    func name(_ place: PhrasePlace, _ name: String) {
        let before = score.selectionModel.phrases
        let request = facadeRequest(["name": ["at": Int(place.ticks.lowerBound), "part": place.part != nil, "name": name] as [String: Any]])
        Task {
            guard await score.phraseSigns.editPhrases(request), score.selectionModel.phrases?.state != before?.state else { return }
            tellEdited(name.isEmpty ? text["polkaPiece.name.gone"] : text.format("polkaPiece.name.done", name), before: before, edited: nil)
        }
    }

    /// A boundary's edit for VoiceOver, which has no drag: as the pencil's tool makes it on the sheet.
    func editBoundary(_ edit: PhraseBoundaryEdit) {
        score.phraseSigns.editBoundary(edit)
    }

    /// «Отменить»: the last edit of the phrases taken back, and said. Changes the phrases and their Undo.
    func undoEdit() {
        host?.closeNotice()
        Task {
            guard await score.phraseSigns.stepPhraseEdit(redo: false) else { return }
            host?.show(PolkaSessionNotice(text: text["polkaPiece.phrases.undone"]))
        }
    }

    /// A boundary set, taken away or moved with the pencil's tool, told with the way back. A boundary set also ends
    /// the pencil's first-open line (`endPencilHint`).
    private func tellBoundary(_ edit: PhraseBoundaryEdit, before: PiecePhrases?) {
        switch edit {
        case .set:
            // The musician's first own boundary ends the pencil's first-open line for every piece (answer 7 of 22.12).
            endPencilHint()
            tellEdited(text["polkaPiece.boundary.set"], before: before, edited: nil)
        case .remove(let at):
            tellEdited(text["polkaPiece.boundary.removed"], before: before, edited: Int(at))
        case .move(let from, _):
            tellEdited(text["polkaPiece.boundary.moved"], before: before, edited: Int(from))
        }
    }

    /// An edit of the phrases told in a light notice with «Отменить», and to VoiceOver; its detail, the parts'
    /// boundaries the edit took with it (`edited`, the boundary edited itself, is none of them).
    private func tellEdited(_ words: String, before: PiecePhrases?, edited: Int?) {
        let lost = PolkaPhraseCue.partsLost(before: before?.state.cuts ?? [], after: score.selectionModel.phrases?.state.cuts ?? [], edited: edited)
        host?.show(PolkaSessionNotice(text: words, detail: lost > 0 ? text.format("polkaPiece.partsGone", String(lost)) : nil, offer: .undoPhrases))
    }

    // MARK: - The pencil

    /// The pencil's lens on or off (kit «Лист на пюпитре»): on, the sheet shows the boundaries of the phrases to tap
    /// and drag and the top bar the pencil's capsule, and the pencil's first-open line goes. Changes
    /// `PhraseSignsModel.tool` and `pencilHint`.
    func setPencil(_ on: Bool) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        if on { closePencilHint() }
        score.phraseSigns.tool = on
    }

    /// The pencil put away by what takes the notes («Крупно»): its lens off if it is on. Changes `PhraseSignsModel.tool`.
    func putPencilAway() {
        if score.phraseSigns.tool { score.phraseSigns.tool = false }
    }

    /// The pencil's first-open line shown where the piece has no phrases, has not shown it and the line is not over
    /// for every piece (`PolkaPencilHint.shows`), and kept as shown on this iPad, so it never shows for the piece
    /// again; a piece that opens with own phrases ends the line for every piece, as a boundary set does. Once, as the
    /// piece opens.
    func offerPencilHint(in defaults: UserDefaults = .standard) {
        guard let phrases = score.selectionModel.phrases else { return }
        guard phrases.units.isEmpty else {
            ViewStates.keepPencilHintOver(in: defaults)
            return
        }
        guard let id = piece.own?.id,
              PolkaPencilHint.shows(phrases: phrases, seen: ViewStates.pencilHintSeen(id, in: defaults),
                                    over: ViewStates.pencilHintOver(in: defaults)) else { return }
        ViewStates.keepPencilHintSeen(id, in: defaults)
        pencilHint = true
    }

    /// The pencil's line put away as the pencil is taken: for this piece, where it has shown.
    func closePencilHint() {
        if pencilHint { pencilHint = false }
    }

    /// The pencil's line over for every piece on this iPad, and put away here: by its ×, or as the musician sets an
    /// own boundary (kit rules of 22.12, Andrei's answer 7). Writes the device's setting `ViewStates.pencilHintOver`.
    func endPencilHint(in defaults: UserDefaults = .standard) {
        ViewStates.keepPencilHintOver(in: defaults)
        closePencilHint()
    }
}
