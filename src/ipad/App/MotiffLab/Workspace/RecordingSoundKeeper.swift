import Foundation

/// How one recording sounds, kept (2.0 stage 2; brief 4.13.10; canvas B-147; decision record 0042): the speed, the
/// pause between laps and the pitch as music-core keeps them in the piece, with the limits it answers
/// (`RecordingWorkAnswer`). The player (`RecordingPlayer`) is the owner of what is heard now: a change goes to it at
/// once and to music-core after it, one call after another; what music-core answers is what the piece's file gets.
@MainActor
final class RecordingSoundKeeper: ObservableObject {
    /// The recording's sound and its limits as music-core keeps them; nil until read, and when the piece cannot say.
    @Published private(set) var work: RecordingWorkAnswer?
    private let piece: OpenPiece
    private let original: String?
    private let player: RecordingPlayer
    /// The calls to music-core, one after another, and how many were made.
    private var keeping: Task<Void, Never>?
    private var sent = 0
    /// A setting changed since the piece's file was last written.
    private var unsaved = false

    private enum Ask {
        case read
        case set(RecordingSoundChange)
        case reset(pitchOnly: Bool)

        /// The call changes what the piece keeps.
        var changes: Bool {
            if case .read = self { false } else { true }
        }
    }

    init(piece: OpenPiece, original: String?, player: RecordingPlayer) {
        self.piece = piece
        self.original = original
        self.player = player
    }

    /// A piece a later version of the app saved: the settings change what is heard and are not saved (0026).
    var readOnly: Bool {
        piece.own?.readOnly == true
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

    /// music-core has answered every call made so far: the settings are kept in the piece.
    func kept() async {
        var seen: Int?
        while seen != sent {
            seen = sent
            await keeping?.value
        }
    }

    /// The piece's file written when a setting changed since it was last written; never for a piece opened read-only,
    /// which music-core refuses to save.
    func save() async {
        await kept()
        guard unsaved, !readOnly, let file = piece.file else { return }
        unsaved = false
        try? await ProjectFiles.save(piece: piece.id, to: file)
    }

    /// A call to music-core, after those made before it. Changes `work` and, for the last call made, the player's
    /// sound, when it is answered.
    private func ask(_ ask: Ask) {
        guard let original else { return }
        let core = PieceCore(piece: piece.id)
        let before = keeping
        sent += 1
        let number = sent
        keeping = Task { [weak self] in
            await before?.value
            let answer: PieceCore.Answer<RecordingWorkAnswer>
            switch ask {
            case .read: answer = await core.recordingWork(original)
            case .set(.speed(let percent)): answer = await core.setRecordingSound(original, speedPercent: percent)
            case .set(.pause(let milliseconds)): answer = await core.setRecordingSound(original, pauseMs: milliseconds)
            case .set(.semitones(let count)): answer = await core.setRecordingSound(original, semitones: count)
            case .set(.cents(let count)): answer = await core.setRecordingSound(original, cents: count)
            case .reset(let pitchOnly): answer = await core.resetRecordingSound(original, pitchOnly: pitchOnly)
            }
            self?.took(answer.value, of: ask, number)
        }
    }

    /// music-core's answer to call `number`. A change it refused (a value past its limits) changed nothing there, so
    /// what it keeps is read again and the sound goes back to that. The player follows the answer of the last call
    /// only: an earlier one would take a later change back for an instant.
    private func took(_ answer: RecordingWorkAnswer?, of ask: Ask, _ number: Int) {
        guard let answer else {
            if ask.changes { self.ask(.read) }
            return
        }
        work = answer
        unsaved = unsaved || ask.changes
        guard number == sent else { return }
        let kept = answer.sound
        if player.tempo.percent != kept.speedPercent { player.tempo.percent = kept.speedPercent }
        if player.lapPause != kept.pauseMs { player.lapPause = kept.pauseMs }
        if player.semitones != kept.semitones { player.semitones = kept.semitones }
        if player.cents != kept.cents { player.cents = kept.cents }
    }
}
