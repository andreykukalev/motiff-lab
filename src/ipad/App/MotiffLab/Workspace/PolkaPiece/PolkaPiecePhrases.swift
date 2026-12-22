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
    /// 20–21 и 5б 22–23». A phrase already divided has the part with the tick divided, the letters after it moving on.
    /// The letters are music-core's, answered with the phrase (`PhraseUnit.splitLetters`); nil before the beats are read.
    static func splitWords(_ place: PhrasePlace, at tick: Double, beats: BarBeats, text: UIText) -> String? {
        let divided = place.unit.parts.first { $0.onset <= tick && tick < $0.end }
        let whole = divided.map { $0.onset..<$0.end } ?? (place.unit.onset..<place.unit.end)
        let index = divided?.index ?? 0
        guard whole.lowerBound < tick, tick < whole.upperBound,
              let first = beats.ends(whole.lowerBound..<tick), let second = beats.ends(tick..<whole.upperBound) else { return nil }
        let letters = place.unit.splitLetters
        func part(_ at: Int, _ bars: (first: BarBeat, last: BarBeat)) -> String {
            let letter = at < letters.count ? letters[at] : ""
            // From a pickup the app's one way of saying it (`barsText`), never «0–3»; else the numbers alone, as
            // the kit writes them after the part's name («5а 20–21»).
            let span = bars.first.bar == 0 ? barsText(0, bars.last.bar, text, short: true)
                : bars.first.bar == bars.last.bar ? String(bars.first.bar)
                : text.format("polkaPiece.split.bars", String(bars.first.bar), String(bars.last.bar))
            return text.format("polkaPiece.split.part", String(place.unit.number) + letter, span)
                : text.format("polkaPiece.split.bars", String(bars.first.bar), String(bars.last.bar))
            return text.format("polkaPiece.split.part", String(place.unit.number) + letter, span)
        }
        return text.format("polkaPiece.split.becomes", part(index, first), part(index + 1, second))
    }

    /// How many parts' boundaries an edit of a phrase's boundary took with it (brief 4.3.19): those of `before` that
    /// `after` has not got, but the `edited` one itself.
    static func partsLost(before: [Int], after: [Int], edited: Int?) -> Int {
        before.filter { $0 != edited && !after.contains($0) }.count
    }
}

/// The musician's phrases on the piece screen (kit rules, «Знак своей фразы», «Части фразы» and «Лист на пюпитре»;
/// brief 4.3.9, 4.3.11, 4.3.14, 4.3.18, 4.3.19): the place named by the own phrase or part it is, what the open strip
/// offers (PolkaPhraseCue) and does, «Назвать», the pencil's lens with its one tool, and each edit told with its way
/// back. The phrases, their edits and their Undo are SelectionModel's through the score; this asks and tells.
extension PolkaPieceSession {
    /// What follows an edit made on the sheet with the pencil's tool. Once, from `wire`.
    func wirePhrases() {
        score.boundaryEdited = { [weak self] edit, before in self?.tellBoundary(edit, before: before) }
    }

    /// The own phrase or part the place is exactly; nil for any other place, or none.
    var phrasePlace: PhrasePlace? {
        let place = score.selectionModel.selection.map { $0.onset..<$0.end }
        return score.selectionModel.phrases?.place(selected: place)
    }

    /// What the open strip's right slot offers now. While the sound plays the cursor moves, so no boundary is
    /// offered at it (E-phrase-cue-3).
    var phraseCue: PolkaPhraseCue? {
        let offer = PolkaPhraseCue.of(phrases: score.selectionModel.phrases, place: score.selectionModel.selection.map { $0.onset..<$0.end },
                                      cursor: player.tick, opening: strip.opening, jumped: jumpedTo, beats: player.barBeats)
        if playing, case .split? = offer { return nil }
        return offer
    }

    // MARK: - Choosing

    /// «Выбрать фразу N», «Выбрать часть 3б», «Продолжить с фразы N», a number or a letter for VoiceOver: the phrase or
    /// part becomes the place, a new place as any other. Changes the place.
    func choose(_ place: PhrasePlace) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        score.pick(place)
    }

    /// A row of «Фразы» touched: the notes go to the phrase or part; the cursor and the place stay. Scrolls the notes.
    func showInNotes(_ place: PhrasePlace) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task { await score.reveal(place.ticks.lowerBound) }
    }

    /// Play of a place that stands beside another (PolkaPlacesCompare): the place it is plays or pauses as Play does;
    /// another becomes the place, a new place as any other, and plays. Changes the place and the sound.
    func listen(_ place: PhrasePlace) {
        guard phrasePlace != place else {
            play()
            return
        }
        Task {
            await score.select(place.span.lowerBound, place.span.upperBound, replaces: true)
            if !playing { play() }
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
        guard remembersPlaces, let piece = score.piece, let place = phrasePlace,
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
            guard await score.editPhrases(facadeRequest(["split": Int(tick)])) else { return }
            tellEdited(text.format("polkaPiece.split.done", String(place.unit.number)), before: before, edited: nil)
        }
    }

    /// «Назвать»: `place` named `name`, "" taking its name away, told with the way back. Changes the phrases and
    /// their Undo.
    func name(_ place: PhrasePlace, _ name: String) {
        let before = score.selectionModel.phrases
        let request = facadeRequest(["name": ["at": Int(place.ticks.lowerBound), "part": place.part != nil, "name": name] as [String: Any]])
        Task {
            guard await score.editPhrases(request), score.selectionModel.phrases?.state != before?.state else { return }
            tellEdited(name.isEmpty ? text["polkaPiece.name.gone"] : text.format("polkaPiece.name.done", name), before: before, edited: nil)
        }
    }

    /// A boundary's edit for VoiceOver, which has no drag: as the pencil's tool makes it on the sheet.
    func editBoundary(_ edit: PhraseBoundaryEdit) {
        score.editBoundary(edit)
    }

    /// The pencil's lens on or off (kit «Лист на пюпитре»): on, the sheet shows the boundaries of the phrases to tap
    /// and drag and the top bar the pencil's capsule, and the pencil's first-open line goes. Changes
    /// `ScoreController.phraseTool` and `pencilHint`.
    func setPencil(_ on: Bool) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        if on { closePencilHint() }
        score.phraseTool = on
    }

    /// «Отменить»: the last edit of the phrases taken back, and said. Changes the phrases and their Undo.
    func undoPhraseEdit() {
        closeNotice()
        Task {
            guard await score.stepPhraseEdit(redo: false) else { return }
            show(PolkaSessionNotice(text: text["polkaPiece.phrases.undone"]))
        }
    }

    /// A boundary set, taken away or moved with the pencil's tool, told with the way back.
    private func tellBoundary(_ edit: PhraseBoundaryEdit, before: PiecePhrases?) {
        switch edit {
        case .set:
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
        show(PolkaSessionNotice(text: words, detail: lost > 0 ? text.format("polkaPiece.partsGone", String(lost)) : nil, undoesPhrases: true))
    }
}
