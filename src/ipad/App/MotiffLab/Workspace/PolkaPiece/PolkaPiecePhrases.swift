import SwiftUI

/// What the phrases ask of the piece screen's session (PolkaPieceSession is it): the notes' sound, and a notice shown
/// over the notes.
@MainActor
protocol PolkaPhrasesHost: AnyObject {
    /// Whether the notes' sound plays.
    var playing: Bool { get }
    /// Play or pause, as the shelf's Play does.
    func play()
    /// A message on the piece's line, told to VoiceOver.
    func show(_ shown: PolkaSessionNotice)
    func closeNotice()
}

/// The musician's phrases on the piece screen (kit rules, «Знак своей фразы», «Части фразы» and «Лист на пюпитре»;
/// brief 4.3.9, 4.3.11, 4.3.14, 4.3.18, 4.3.19): the place named by the own phrase or part it is, what the
/// shelf's arrows step by (PolkaPieceLeafing), «Назвать», the pencil's lens with its one tool and its first-open line, the
/// pictures of the phrases' starts, and each edit told with its way back. The phrases, their edits and their Undo are
/// SelectionModel's through the score's signs (PhraseSignsModel); this asks and tells, and owns only what the screen
/// keeps about them: the pencil's line.
@MainActor
final class PolkaPiecePhrases: ObservableObject {
    /// The starts of the phrases in notes as pictures, for the rows of «Фразы» (PolkaExcerptImages): made once each,
    /// drawn by the score's page.
    let excerpts: PolkaExcerptImages
    /// The own phrase or the line at the cursor, to take where no place is chosen; and the shelf's arrows.
    let atCursor: PolkaPlaceAtCursor
    let arrows: PolkaPhraseArrows
    /// «Стр. | Фразы»: what the arrows step by, and the map is divided by.
    let leafing: PolkaPieceLeafing
    /// The piece's bookmarks: the flag of the shelf's place, their signs and their list.
    let bookmarks: PolkaPieceBookmarks
    /// The first-open line of the pencil shows (canvas B-01; PolkaPencilHint): once for a piece, until closed.
    @Published private(set) var pencilHint = false
    /// The session that plays and tells; set once by it.
    weak var host: PolkaPhrasesHost?
    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private let text: UIText

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText) {
        self.piece = piece
        self.score = score
        self.player = player
        self.text = text
        excerpts = PolkaExcerptImages(page: score.scorePage)
        let atCursor = PolkaPlaceAtCursor(score: score, player: player)
        self.atCursor = atCursor
        arrows = PolkaPhraseArrows(score: score, player: player, atCursor: atCursor, text: text)
        leafing = PolkaPieceLeafing(piece: piece, score: score)
        bookmarks = PolkaPieceBookmarks(score: score, player: player, text: text)
    }

    /// What follows an edit made on the sheet with the pencil's tool, the cursor and the place; `told`, the session's
    /// notices. Once, from the session's `wire`.
    func wire(told: PolkaTold) {
        atCursor.wire()
        arrows.wire()
        leafing.wire()
        bookmarks.wire(told: told)
        arrows.tell = { [weak self] in self?.host?.show($0) }
        score.phraseSigns.boundaryEdited = { [weak self] edit, before in self?.tellBoundary(edit, before: before) }
    }

    /// The own phrase or part the place is exactly; nil for any other place, or none.
    var place: PhrasePlace? {
        let chosen = score.selectionModel.selection.map { $0.onset..<$0.end }
        return score.selectionModel.phrases?.place(selected: chosen)
    }

    /// The chosen place as the shelf's block (`titled`, a bookmark's own name too) or a panel's row names it (`PlaceName`, the one rule).
    func words(of chosen: ScoreSelection, titled: Bool) -> PlaceName {
        PlaceName.of(score.selectionModel.phrases?.place(selected: chosen.onset..<chosen.end),
                     at: chosen.address(in: player.barBeats), titled: titled, named: titled ? bookmarks.name(of: chosen) : nil, text)
    }

    /// The name the musician gave the chosen place, its phrase's or part's else its bookmark's; "" for none.
    func nameGiven(to chosen: ScoreSelection) -> String {
        let own = score.selectionModel.phrases?.place(selected: chosen.onset..<chosen.end)
        return own?.name ?? bookmarks.name(of: chosen) ?? ""
    }

    // MARK: - Choosing

    /// «Выбрать фразу N», «Выбрать часть 3б», a number or a letter for VoiceOver: the phrase or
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

    /// Play of a place that stands beside another (PolkaPieceCompare), by what selects it: the place it is plays or pauses as Play does;
    /// another becomes the place, a new place as any other, and plays. Changes the place and the sound.
    func listen(_ span: Range<Double>) {
        guard score.selectionModel.selection.map({ $0.onset..<$0.end }) != span else {
            host?.play()
            return
        }
        Task {
            await score.select(span.lowerBound, span.upperBound, replaces: true)
            if host?.playing == false { host?.play() }
        }
    }

    // MARK: - Editing

    /// «Назвать»: `place` named `name`, "" taking its name away, told with the way back. Changes the phrases and
    /// their Undo.
    func name(_ place: PhrasePlace, _ name: String) {
        let before = score.selectionModel.phrases
        let request = facadeRequest(["name": ["at": Int(place.ticks.lowerBound), "part": place.part != nil, "name": name] as [String: Any]])
        Task {
            guard await score.phraseSigns.editPhrases(request), score.selectionModel.phrases?.state != before?.state else { return }
            host?.show(edited(name.isEmpty ? text["polkaPiece.name.gone"] : text.format("polkaPiece.name.done", name), before: before))
        }
    }

    /// «Сделать фразой»: the chosen place a phrase as it is, under the name it had, told with the way back. The place stays
    /// chosen. Changes the phrases and their Undo.
    func make(_ chosen: ScoreSelection) {
        let before = score.selectionModel.phrases
        Task {
            guard await score.phraseSigns.editPhrases(facadeRequest(["make": ["onset": Int(chosen.onset), "end": Int(chosen.end)]])),
                  let made = score.selectionModel.phrases?.unit(at: chosen.onset) else { return }
            // The musician set phrases by themselves: the pencil's first-open line has nothing more to say (answer 7 of 22.12).
            endPencilHint()
            host?.show(edited(text.format("polkaPiece.makePhrase.done", String(made.number)), before: before))
        }
    }

    /// «Убрать фразу»: the phrase gone, those beside it as they were; the place stays chosen, and «Вернуть» brings the phrase
    /// back with its name. Changes the phrases and their Undo.
    func remove(_ phrase: PhraseUnit) {
        let before = score.selectionModel.phrases
        Task {
            guard await score.phraseSigns.editPhrases(facadeRequest(["unmake": Int(phrase.onset)])) else { return }
            host?.show(gone(phrase, before: before))
        }
    }

    /// «Вернуть» of «Фраза 2 убрана»: the phrase back as it was. Changes the phrases and their Undo.
    func putPhraseBack() {
        host?.closeNotice()
        Task { await score.phraseSigns.stepPhraseEdit(redo: false) }
    }

    /// A boundary's edit for VoiceOver, which has no drag: as the pencil's tool makes it on the sheet.
    func editBoundary(_ edit: PhraseBoundaryEdit) {
        score.phraseSigns.editBoundary(edit)
    }

    /// «Отменить»: the last edit of the phrases taken back, and said.
    func undoEdit() { stepEdit(redo: false) }

    /// The last edit of the phrases taken back, or the one taken back last done again (`redo`), and said. Changes the phrases and
    /// their steps.
    func stepEdit(redo: Bool) {
        host?.closeNotice()
        Task {
            guard await score.phraseSigns.stepPhraseEdit(redo: redo) else { return }
            tell(PolkaSessionNotice(text: text[redo ? "polkaPiece.phrases.redone" : "polkaPiece.phrases.undone"]))
        }
    }

    /// A boundary set, taken away or moved with the pencil's tool, told with the way back. A boundary set also ends
    /// the pencil's first-open line (`endPencilHint`).
    private func tellBoundary(_ edit: PhraseBoundaryEdit, before: PiecePhrases?) {
        switch edit {
        case .set:
            // The musician's first own boundary ends the pencil's first-open line for every piece (answer 7 of 22.12).
            endPencilHint()
            tell(edited(text["polkaPiece.boundary.set"], before: before))
        case .remove(let at):
            // A phrase's own edge, no other's: the phrase went with it.
            if let phrase = before?.alone(at: at) { return tell(gone(phrase, before: before)) }
            tell(edited(text["polkaPiece.boundary.removed"], before: before, at: Int(at)))
        case .move(let from, _):
            tell(edited(text["polkaPiece.boundary.moved"], before: before, at: Int(from)))
        }
    }

    private func gone(_ phrase: PhraseUnit, before: PiecePhrases?) -> PolkaSessionNotice {
        edited(text.format("polkaPiece.phrase.removed", String(phrase.number)), before: before, offer: .putPhraseBack)
    }

    /// What an edit of the phrases is told with: «Отменить» (or `offer`) and, after its words, the parts' boundaries
    /// the edit took with it (the boundary edited itself, `at`, is none of them).
    private func edited(_ words: String, before: PiecePhrases?, at: Int? = nil, offer: PolkaSessionNotice.Offer = .undoPhrases) -> PolkaSessionNotice {
        let lost = Self.partsLost(before: before?.state.cuts ?? [], after: score.selectionModel.phrases?.state.cuts ?? [], edited: at)
        return PolkaSessionNotice(text: words, detail: lost > 0 ? text.format("polkaPiece.partsGone", String(lost)) : nil, offer: offer)
    }

    /// A boundary's edit or a step back told over the shelf; while the pencil's tool is on, whose «Отменить» stands in its panel or over its sign,
    /// only to VoiceOver (B-17 draws no line). What is done from the place's panel is always told over the shelf.
    private func tell(_ notice: PolkaSessionNotice) {
        guard score.phraseSigns.tool else { host?.show(notice); return }
        // A notice still standing offers to take back an earlier edit, and its button would take back this one.
        host?.closeNotice()
        UIAccessibility.post(notification: .announcement, argument: notice.said)
    }

    /// How many parts' boundaries an edit of a phrase's boundary took with it (brief 4.3.19): those of `before` that
    /// `after` has not got, but the `edited` one itself.
    nonisolated static func partsLost(before: [Int], after: [Int], edited: Int?) -> Int {
        before.filter { $0 != edited && !after.contains($0) }.count
    }

    // MARK: - The pencil

    /// The pencil's lens on or off (kit «Лист на пюпитре»): on, the sheet shows the boundaries of the phrases to tap
    /// and drag and the pencil's panel stands over the map, and the pencil's first-open line goes. Changes
    /// `PhraseSignsModel.tool` and `pencilHint`.
    func setPencil(_ on: Bool) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        if on { closePencilHint() }
        score.phraseSigns.tool = on
    }

    /// The pencil put away by what takes the notes (the panel «Падающие ноты»): its lens off if it is on. Changes `PhraseSignsModel.tool`.
    func putPencilAway() {
        if score.phraseSigns.tool { score.phraseSigns.tool = false }
    }

    /// The pencil's first-open line shown where the piece has no phrases, has not shown it and the line is not over
    /// for every piece (`PolkaPencilHint.shows`), and kept as shown on this iPad, so it never shows for the piece
    /// again; a piece that opens with own phrases ends the line for every piece, as a boundary set does, and one opened only
    /// to read, with no pencil, has none. Once, as the
    /// piece opens.
    func offerPencilHint(in defaults: UserDefaults = .standard) {
        guard let phrases = score.selectionModel.phrases else { return }
        guard phrases.units.isEmpty else {
            ViewStates.keepPencilHintOver(in: defaults)
            return
        }
        guard !piece.readOnly, let id = piece.own?.id,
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
