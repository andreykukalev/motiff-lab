import Combine
import Foundation

/// The resume point of a visit to a piece (#327): where the musician stopped, as music-core keeps it in the project
/// (`resume`, `resume.save`), its file written after it (`PieceFileKeeper`). Read as the piece opens; kept as the sound
/// stops, soon after the place, the cursor, the speed, the hand or the repeat changed, now and then while the notes
/// sound, and as the screen goes or the app is left, so an app closed at any moment opens the piece where it was. The
/// one owner of which point this visit keeps and of when. What the screen does with the place read is
/// PolkaPieceAsLeft's. Music-core runs off the main thread (`MusicCore.run`).
@MainActor
final class PolkaPieceResume: PieceWorkKeeping {
    /// The resume point this visit keeps (music-core's id), once read or saved.
    private var point: String?
    private let piece: Int32
    /// The piece's project id, by which this iPad keeps the exact tempo (KeptTempo): known though the sound never loads.
    private let project: String?
    private let score: ScoreController
    private let player: Player
    /// Where the musician is, to keep, told by the session; nil while nothing is to be kept.
    private var place: @MainActor () -> ResumePlace.Now? = { nil }
    /// The place kept last, so one that has not changed is not kept again.
    private var kept: ResumePlace.Now?
    /// When a change of the place is kept.
    private let soon = KeepingSoon()
    /// The calls to music-core, one after another: the first makes the visit's point and the next change it.
    private var keeping: Task<Void, Never>?
    private var following: Set<AnyCancellable> = []
    /// The screen has gone (`leave`): a piece still opening then is not followed.
    private var gone = false

    init(piece: Int32, project: String?, score: ScoreController, player: Player) {
        self.piece = piece
        self.project = project
        self.score = score
        self.player = player
    }

    /// The project's latest resume point; nil where it has none.
    func read() async -> ResumePlace? {
        let id = piece
        let answer = await MusicCore.run { PieceCore(piece: id).send(.resume) }
        guard let place = ResumePlace(answer: answer) else { return nil }
        point = place.id
        return place
    }

    /// The tempo the piece was left at: exact where this iPad keeps it, else the whole percent of `place`.
    func share(at place: ResumePlace) -> Double {
        KeptTempo.share(filePercent: place.tempoPercent, piece: project)
    }

    /// Where the musician is now, read before the player stops, with the `cursor` (the player's unless given); while bars
    /// sound alone (`Player.alone`), where the piece stood before them. No hand where the notes have none apart, or the
    /// sound did not load to tell it: the point keeps its own.
    func now(cursor: Double? = nil) -> ResumePlace.Now {
        let stood = player.alone?.before
        return ResumePlace.Now(
            passage: score.selectionModel.selection.map { $0.onset..<$0.end },
            tick: stood?.tick ?? cursor ?? player.tick,
            focused: score.focusModel.focused,
            share: player.tempo.share,
            hands: player.handsHeld.canSeparate ? player.sound.hands : nil,
            loop: stood.map { PlaybackModel.engineLoop($0) != nil } ?? (player.loop != nil)
        )
    }

    /// From here on what changes in where the musician is (`place`) is kept. Once, as the piece stands where it was left.
    func follow(_ place: @escaping @MainActor () -> ResumePlace.Now?) {
        guard !gone else { return }
        self.place = place
        kept = place()
        soon.keep = { [weak self] in self?.keepChange() }
        Publishers.MergeMany([
            player.$tick.removeDuplicates().map { _ in }.eraseToAnyPublisher(),
            player.$loop.removeDuplicates().map { _ in }.eraseToAnyPublisher(),
            player.$sound.map(\.hands).removeDuplicates().map { _ in }.eraseToAnyPublisher(),
            player.tempo.$share.removeDuplicates().map { _ in }.eraseToAnyPublisher(),
            score.selectionModel.$selection.map { _ in }.eraseToAnyPublisher(),
            score.focusModel.$focused.removeDuplicates().map { _ in }.eraseToAnyPublisher(),
        ]).sink { [weak self] in self?.changed() }.store(in: &following)
        // On the next turn, when the player has stopped where the cursor stays; after bars heard alone, whose end puts the
        // cursor and the repeat back later (`PolkaHeardAlone`), as after any other change.
        player.$state.removeDuplicates().filter { $0 == .stopped }.map { [player] _ in player.hearingAlone }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] alone in self?.stopped(alone: alone) }.store(in: &following)
    }

    /// Something of the place changed: it is kept in its time.
    private func changed() {
        soon.changed(sounding: player.state == .playing)
    }

    private func stopped(alone: Bool) {
        guard alone else { return soon.now() }
        soon.stop()
        changed()
    }

    private func keepChange() {
        if let now = place(), now != kept { keep(now) }
    }

    /// Asks music-core to keep `now` as the project's resume point (`resume.save`), after what it was asked before; nil
    /// keeps nothing. `allKept` ends when it is kept.
    private func keep(_ now: ResumePlace.Now?) {
        guard let now else { return }
        kept = now
        let before = keeping
        keeping = Task {
            await before?.value
            await save(now)
        }
    }

    /// The screen goes, or the piece is about to open again on other notes: `now` is kept, the last of this visit, and nothing
    /// after it changes the point.
    func leave(_ now: ResumePlace.Now?) {
        guard !gone else { return }
        gone = true
        following = []
        place = { nil }
        soon.stop()
        keep(now)
    }

    /// The piece stays on the screen after all: it is followed again.
    func stays(_ place: @escaping @MainActor () -> ResumePlace.Now?) {
        gone = false
        follow(place)
    }

    /// Where the musician is now is kept, though its time has not come: another piece is taking the screen while the notes
    /// sound, or the app is left.
    func keepLast() async {
        keepChange()
        await allKept()
    }

    /// Ends when everything asked to be kept is.
    func allKept() async {
        await keeping?.value
    }

    private func save(_ now: ResumePlace.Now) async {
        let id = piece
        let request = ResumePlace.saveRequest(
            id: point, passage: now.passage, at: now.tick, focused: now.focused, share: now.share, hands: now.hands, loop: now.loop, now: Date()
        )
        let answer = await MusicCore.run { PieceCore(piece: id).send(.resumeSave, request) }
        if let saved = facadeObject(answer)?["saved"] as? [String: Any], let kept = ResumePlace(point: saved) {
            point = kept.id
            KeptTempo.keep(now.share, piece: project)
        }
    }
}
