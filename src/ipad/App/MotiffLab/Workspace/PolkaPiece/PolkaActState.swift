import SwiftUI

/// The open piece as the actions by words find it: how what they change stands, why nothing can be done now, and each part
/// put back by the Undo it has for the musician's own hand. It holds nothing: the session's models own every part.
@MainActor
struct PolkaActState {
    let session: PolkaPieceSession
    let beside: PolkaPlacesBeside?

    var score: ScoreController { session.score }
    var player: Player { session.player }
    var bookmarks: ContentsController { session.phrases.bookmarks.kept }

    /// The notes are not what the musician looks at, so an action could not be seen: a recording or other notes lie over them, or they
    /// are read at sight. Over the piece's PDF they show again for what is done in them (`PolkaAssistantActs.toNotes`).
    var closed: PolkaActTrouble? {
        if score.cover == .recording { return .recordingOpen }
        if score.cover == .others { return .othersOpen }
        return PageViewModel.shared.concert ? .sightReading : nil
    }

    /// Whether the piece sounds; a stretch heard alone (an answer's «Сыграть») is not it.
    var sounds: Bool { player.state != .stopped && !player.hearingAlone }

    /// The chosen place as the app's line names it.
    var place: PolkaActPlace? {
        score.selectionModel.selection.map { chosen in
            PolkaActPlace(name: session.phrases.words(of: chosen, titled: true),
                          spokenBars: session.address(of: chosen).words(session.text))
        }
    }

    /// What sounds, for the app's line; nil while nothing does.
    var sounding: PolkaActWords.Sounding? {
        guard sounds else { return nil }
        return PolkaActWords.Sounding(place: place, repeats: place != nil && player.cycle)
    }

    // MARK: - How the parts stand

    func now(_ parts: Set<PolkaActPart>) -> PolkaActNow {
        PolkaActNow(values: Dictionary(uniqueKeysWithValues: parts.map { ($0, value(of: $0)) }), cursor: player.tick)
    }

    private func value(of part: PolkaActPart) -> PolkaActValue {
        switch part {
        case .labels: .labels(session.labels.kept)
        case .bookmarks: .bookmarks(bookmarks.shelf?.bookmarks ?? [])
        case .phrases: .phrases(score.selectionModel.phrases?.state)
        case .beside: .beside(beside?.shown)
        case .hands: .hands(player.sound.hands)
        case .speed: .tempo(player.tempo.share, ramp: player.tempo.ramp)
        case .repeats: .repeats(score.selectionModel.selection == nil ? nil : player.cycle)
        case .place: .place(SelectionSpan(score.selectionModel.chosen))
        case .cursor: .cursor(player.tick, playing: sounds)
        case .sound: .sound(sounds)
        }
    }

    /// Waits until the engine tells the cursor at the start of the chosen place, where a new place and «Повтор» take it, so
    /// that the move is this action's and not the musician's.
    func cursorAtPlace() async {
        guard player.ready, let start = player.selection?.lowerBound else { return }
        _ = await settled { sounds || abs(player.tick - start) < 1 }
    }

    /// What stands over the notes gives way (`PolkaPlacesBeside.leave`). The whole piece's sound stops then, and this waits
    /// until the engine tells it, so that the stop is this action's and a Play after it starts the sound.
    func leaveBeside(for next: PolkaPlacesBeside.Shown? = nil) async {
        let whole = beside?.shown == .whole
        beside?.leave(for: next, in: session)
        if whole { _ = await settled { player.state == .stopped } }
    }

    // MARK: - Putting back

    /// Each part back as it stood (`before`), the marks first, as music-core may refuse them; false when one could not be.
    /// A sound the actions started stops before the rest and one they stopped goes on after it, from `cursor`'s place,
    /// in the notes: the piece's PDF is never played.
    func putBack(_ before: [PolkaActPart: PolkaActValue], cursor: Double) async -> Bool {
        if case .place(let span)? = before[.place], !canBringPlace(to: span) { return false }
        if case .sound(false)? = before[.sound] { session.stopSound() }
        if case .labels(let labels)? = before[.labels], !(await session.labels.restore(labels, from: session.labels.kept)) { return false }
        if case .bookmarks(let kept)? = before[.bookmarks], !(await takeOut(allBut: kept)) { return false }
        if case .phrases(let state)? = before[.phrases], !(await stepPhrases(to: state)) { return false }
        if case .beside(let shown)? = before[.beside] { beside?.shown = shown }
        if case .hands(let hands)? = before[.hands] { player.sound.hands = hands }
        // While the place it repeats is still chosen.
        if case .repeats(let on?)? = before[.repeats], player.cycle != on { player.apply(.cycle) }
        if case .place(let span)? = before[.place], !(await bringPlace(to: span, cursor: cursor)) { return false }
        if case let .tempo(share, ramp)? = before[.speed] { await bringTempo(share, ramp) }
        if case .cursor(let at, _)? = before[.cursor] {
            player.apply(.place(at))
            await score.reveal(at)
            // A sound that goes on after it starts from there, not from where the engine still is.
            _ = await settled { sounds || !player.ready || abs(player.tick - at) < 1 }
        }
        if case .sound(true)? = before[.sound], !sounds {
            session.tools.acts.toNotes()
            session.play()
        }
        return true
    }

    /// The bookmarks put in since `kept` taken out.
    private func takeOut(allBut kept: [Bookmark]) async -> Bool {
        let added = (bookmarks.shelf?.bookmarks ?? []).filter { bookmark in !kept.contains { $0.id == bookmark.id } }
        return await bookmarks.remove(added)
    }

    /// The tempo as it was, and «Ускорять по кругу» from the round it had come to, once its place is played round again.
    private func bringTempo(_ share: Double, _ ramp: TempoRamp.Run?) async {
        player.tempo.share = share
        if let ramp, await settled({ PlaybackModel.engineLoop(player.model) == ramp.passage }) { player.tempo.resumeRamp(ramp) }
    }

    /// The phrases' own Undo, a step for each boundary set.
    private func stepPhrases(to state: PhraseState?) async -> Bool {
        while score.selectionModel.phrases?.state != state {
            guard await score.phraseSigns.stepPhraseEdit(redo: false) else { return false }
        }
        return true
    }

    private func canBringPlace(to span: SelectionSpan?) -> Bool {
        score.selectionModel.steps.done.contains { $0.before == span }
    }

    /// «Вернуть» of a new place (`PolkaPieceSession.bringPlaceBack`), from the first place the actions chose.
    private func bringPlace(to span: SelectionSpan?, cursor: Double) async -> Bool {
        let selection = score.selectionModel
        while let step = selection.steps.done.last, step.before != span { _ = selection.undo() }
        session.bringPlaceBack(cursor: cursor)
        return await settled { SelectionSpan(selection.selection) == span }
    }
}
