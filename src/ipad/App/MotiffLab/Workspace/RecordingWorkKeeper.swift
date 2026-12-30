import Foundation

/// What the musician made of one recording, kept (2.0 stage 2; brief 4.13.10; canvas B-147, B-148; decision record
/// 0042): its saved segments and marks, and how it sounds (the speed, the pause between laps, the pitch), as music-core
/// keeps them in the piece, with the limits it answers (`RecordingWorkAnswer`). The one reader and writer of that
/// answer: every call goes after those made before it, and what music-core answers is what the piece's file gets.
/// The player (`RecordingPlayer`) is the owner of what is heard now: a change of the sound goes to it at once and to
/// music-core after it. For a piece opened read-only music-core takes no new segment or mark, and its file is never written.
@MainActor
final class RecordingWorkKeeper: ObservableObject, PieceWorkKeeping {
    /// The recording's segments, marks, sound and limits as music-core keeps them; nil until read, and when the piece
    /// cannot say.
    @Published private(set) var work: RecordingWorkAnswer?
    private let piece: OpenPiece
    private let original: String?
    private let player: RecordingPlayer
    /// The calls to music-core, one after another, and how many were made.
    private var keeping: Task<Answered?, Never>?
    private var sent = 0

    /// music-core's answer to a call, and the entries the list had when the call's turn came.
    private struct Answered: Sendable {
        let work: RecordingWorkAnswer
        let before: [RecordingWorkAnswer.Segment]
    }

    private enum Ask {
        case read
        case set(RecordingSoundChange)
        case reset(pitchOnly: Bool)
        /// A segment, or with no end a mark, made at `now` (the device's time, ISO 8601).
        case add(RecordingSegment, name: String?, now: String)
        case restore(RecordingWorkAnswer.Segment)
        case rename(id: String, to: String?)
        case move(id: String, to: RecordingSegment)
        case remove(id: String)

        /// The call changes what the piece keeps.
        var changes: Bool {
            if case .read = self { false } else { true }
        }
    }

    init(piece: OpenPiece, original: String?, player: RecordingPlayer) {
        self.piece = piece
        self.original = original
        self.player = player
        PieceFileKeeper.shared.keep(piece, with: self)
    }

    /// A piece a later version of the app saved: the settings change what is heard and are not saved, and no segment
    /// or mark is made, named or removed (0026).
    var readOnly: Bool {
        piece.readOnly
    }

    /// The recording's sound read as the piece keeps it: the player sounds so from its first note.
    func read() async {
        ask(.read)
        await kept()
    }

    /// The speed, the pause between laps or the pitch changed: heard at once, then kept by music-core. The player
    /// keeps a value within its own range, and that is the value sent: music-core changes nothing for one past its
    /// limits.
    func set(_ change: RecordingSoundChange) {
        let heard: RecordingSoundChange
        switch change {
        case .speed(let percent):
            player.tempo.percent = percent
            heard = .speed(player.tempo.percent)
        case .pause(let milliseconds):
            player.lapPause = milliseconds
            heard = .pause(player.lapPause)
        case .semitones(let count):
            player.semitones = count
            heard = .semitones(player.semitones)
        case .cents(let count):
            player.cents = count
            heard = .cents(player.cents)
        }
        ask(.set(heard))
    }

    /// «Сбросить» (the recording's own pitch, the speed and the pause as set) or «Вернуть как в записи» (all its own):
    /// music-core says what that is, and the sound follows its answer.
    func reset(pitchOnly: Bool) {
        ask(.reset(pitchOnly: pitchOnly))
    }

    /// A segment from `start` to `end` saved, or with no end a mark at `start`, named or not, as music-core holds one
    /// to the length it knows (`RecordingWorkAnswer.held`). Answers the entry made, nil when none was: what
    /// the piece keeps was not read, or music-core refused it, as it does on a piece opened read-only. The entry made is the one the list had
    /// not when this call's turn came, after every call made before it, so calls that overlap (a mark put while a
    /// segment is being saved) each answer their own.
    func add(start: Int, end: Int?, name: String?) async -> RecordingWorkAnswer.Segment? {
        let made = await change(.add(RecordingSegment(start: start, end: end), name: name, now: SourcesController.now()))
        return made.flatMap { $0.work.made(since: $0.before) }
    }

    /// A segment or mark removed put back as it was, under its id (the undo of a removal).
    func restore(_ entry: RecordingWorkAnswer.Segment) async -> RecordingWorkAnswer? {
        await change(.restore(entry))?.work
    }

    /// A segment or mark named anew, nil for no name; where it stands stays.
    func rename(_ entry: RecordingWorkAnswer.Segment, to name: String?) async -> RecordingWorkAnswer? {
        await change(.rename(id: entry.id, to: name))?.work
    }

    /// A segment's edges moved, held as `add` holds a new one; its name stays.
    func move(_ entry: RecordingWorkAnswer.Segment, to stretch: RecordingSegment) async -> RecordingWorkAnswer? {
        await change(.move(id: entry.id, to: stretch))?.work
    }

    /// A segment or mark removed; the answer has it as `removed`, for `restore`.
    func remove(_ entry: RecordingWorkAnswer.Segment) async -> RecordingWorkAnswer? {
        await change(.remove(id: entry.id))?.work
    }

    /// A change of the segments and marks asked of music-core, and its answer; nil where it refused.
    /// Ends once it is in the piece's file.
    private func change(_ ask: Ask) async -> Answered? {
        guard let answered = await self.ask(ask)?.value else { return nil }
        await save()
        return answered
    }

    /// music-core has answered every call made so far: what was changed is kept in the piece.
    func kept() async {
        var seen: Int?
        while seen != sent {
            seen = sent
            _ = await keeping?.value
        }
    }

    /// Everything changed so far is in the piece's file (`PieceFileKeeper`, which writes each change as it is made);
    /// nothing for a piece opened read-only.
    func save() async {
        await PieceFileKeeper.shared.settled(piece.id)
    }

    /// Every change asked so far has reached the piece, the calls still waiting for those before them too.
    func keepLast() async {
        await kept()
    }

    /// The recording's screen goes: everything changed is in the piece's file, and the file of a piece that is only its
    /// recording is written even with nothing changed, as every piece's is when its screen goes: it says when the piece
    /// was opened last. A recording of a piece with notes leaves that to the notes' screen, which stays.
    func leave() async {
        await save()
        guard !readOnly, piece.recording != nil, let file = piece.file else { return }
        try? await ProjectFiles.save(piece: piece.id, to: file)
    }

    /// A call to music-core, after those made before it; the task ends with its answer, nil when the call failed.
    /// Changes `work` and, for the last call made, the player's sound, when it is answered.
    @discardableResult
    private func ask(_ ask: Ask) -> Task<Answered?, Never>? {
        guard let original else { return nil }
        let core = PieceCore(piece: piece.id)
        let before = keeping
        sent += 1
        let number = sent
        let asked = Task { [weak self] () -> Answered? in
            _ = await before?.value
            let had = self?.work
            let answer = await RecordingWorkKeeper.answer(to: ask, of: core, original, had: had)
            self?.took(answer, of: ask, number)
            return answer.map { Answered(work: $0, before: had?.segments ?? []) }
        }
        keeping = asked
        return asked
    }

    /// The facade call an ask is (decision record 0042, 11), and its answer; `had` is what music-core kept when the
    /// call's turn came, so a name and edges changed one after the other keep each other. A segment or mark is added only to a
    /// list that was read, held as music-core will hold it.
    private static func answer(to ask: Ask, of core: PieceCore, _ original: String, had: RecordingWorkAnswer?) async -> RecordingWorkAnswer? {
        switch ask {
        case .read: return await core.recordingWork(original).value
        case .set(.speed(let percent)): return await core.setRecordingSound(original, speedPercent: percent).value
        case .set(.pause(let milliseconds)): return await core.setRecordingSound(original, pauseMs: milliseconds).value
        case .set(.semitones(let count)): return await core.setRecordingSound(original, semitones: count).value
        case .set(.cents(let count)): return await core.setRecordingSound(original, cents: count).value
        case .reset(let pitchOnly): return await core.resetRecordingSound(original, pitchOnly: pitchOnly).value
        case .add(let stretch, let name, let now):
            guard let held = had?.held(stretch) else { return nil }
            return await core.addRecordingSegment(original, startMs: held.start, endMs: held.end, name: name, now: now).value
        case .restore(let entry): return await core.restoreRecordingSegment(original, entry).value
        case .rename(let id, let name):
            guard let kept = had?.segments.first(where: { $0.id == id }) else { return nil }
            return await core.changeRecordingSegment(original, id: id, name: name, startMs: kept.startMs, endMs: kept.endMs).value
        case .move(let id, let stretch):
            guard let kept = had?.segments.first(where: { $0.id == id }), let held = had?.held(stretch) else { return nil }
            return await core.changeRecordingSegment(original, id: id, name: kept.name, startMs: held.start, endMs: held.end).value
        case .remove(let id): return await core.removeRecordingSegment(original, id: id).value
        }
    }

    /// music-core's answer to call `number`. A change it refused (a value past its limits, a segment past the length
    /// it knows) changed nothing there, so what it keeps is read again and the sound goes back to that. The player
    /// follows the answer of the last call only: an earlier one would take a later change back for an instant.
    private func took(_ answer: RecordingWorkAnswer?, of ask: Ask, _ number: Int) {
        guard let answer else {
            if ask.changes { self.ask(.read) }
            return
        }
        work = answer
        guard number == sent else { return }
        let kept = answer.sound
        if player.tempo.percent != kept.speedPercent { player.tempo.percent = kept.speedPercent }
        if player.lapPause != kept.pauseMs { player.lapPause = kept.pauseMs }
        if player.semitones != kept.semitones { player.semitones = kept.semitones }
        if player.cents != kept.cents { player.cents = kept.cents }
    }
}
