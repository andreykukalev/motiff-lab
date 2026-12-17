import Combine
import SwiftUI

/// One open recording on its screen of the kit «Полка» (version 2.0, stage 2; brief 4.13.10; canvas B-145, B-118): the
/// sound's player (`RecordingPlayer`, the one owner of the position, the segment, «Повтор» and the speed), the wave read
/// from the sound's copy on this iPad, and what the screen tells. The screen (PolkaRecordingScreen), its wave and its
/// shelf only draw what this and the player hold and hand the musician's actions in. Nothing is saved in this part, so a
/// piece opened read-only (a later version's file) plays as any other.
@MainActor
final class PolkaRecordingSession: ObservableObject {
    /// The piece's sound as the screen has it.
    enum Sound: Equatable {
        /// Being opened: the screen is drawn and Play waits.
        case loading
        case ready
        /// No copy of the sound on this iPad: the piece came from online, where a recording's sound never goes (0030).
        case missing
        case failed(RecordingPlayer.Failure)
    }

    let piece: OpenPiece
    let player = RecordingPlayer()
    let text = UIText.current
    @Published private(set) var sound = Sound.loading
    /// How loud the recording is along its length; nil until its levels are read, and when they cannot be.
    @Published private(set) var wave: RecordingWave?
    @Published private(set) var notice: PolkaPieceSession.Notice?
    /// The times the player's state changed or the musician put the sound somewhere. The player publishes no position,
    /// so what shows it (PolkaRecordingFollowing) is drawn anew for each while the sound stands; and the screen's views
    /// observe this session alone, reading the player's state as they are drawn.
    @Published private(set) var moves = 0
    /// Where the sound was heard at the frame last drawn, read from the player once for all that shows it.
    private var read: (frame: Date, moves: Int, heard: Int)?
    private var presses = RecordingMarkPresses()
    /// The whole segment the last press took off, for the notice's «Вернуть прежнее».
    private var taken: RecordingSegment?
    private var following: Set<AnyCancellable> = []
    private var noticeEnds: Task<Void, Never>?
    private var asked = false

    init(piece: OpenPiece) {
        ProbeCounts.shared.mark("screen")
        self.piece = piece
    }

    // MARK: - The sound and the wave

    /// The screen appeared: the sound's copy on this iPad is opened and its levels are read, side by side (the levels as
    /// kept from the last opening, `RecordingLevelsCache`). The opening's speed mark ends when Play can answer, or it is
    /// known that it cannot; the wave may come after. Once.
    func appeared() async {
        guard !asked else { return }
        asked = true
        wire()
        guard let project = piece.own?.id, let original = piece.recording,
              let url = OriginalSounds.file(project: project, original: original) else {
            sound = .missing
            return PolkaSpeed.endOpening()
        }
        async let levels = RecordingWave.read(url, every: RecordingWave.fine)
        await player.load(url)
        sound = player.failure.map(Sound.failed) ?? .ready
        ProbeCounts.shared.mark("sound")
        PolkaSpeed.endOpening()
        wave = await levels
        ProbeCounts.shared.mark("wave")
    }

    /// The screen went: the sound stops and its audio with it.
    func disappeared() {
        player.shutdown()
    }

    private func wire() {
        // Every change of the player's (a segment set, the sound started or stopped by a press or by itself, «Повтор»)
        // draws the screen anew, on the next turn of the main queue, when the change is made.
        player.objectWillChange.sink { [weak self] _ in self?.moves += 1 }.store(in: &following)
        player.$halt.compactMap { $0 }.sink { [weak self] halt in self?.say(halt) }.store(in: &following)
        #if DEBUG
        ScreensProbe.recording = { [weak self] in self?.probed }
        #endif
    }

    /// Why what needs the sound cannot act: it is being opened, it is not on this iPad, or it could not be read.
    var soundWaits: String? {
        sound.words(text)?.short
    }

    /// What Play is called while the sound stands, the name the screen's texts send the musician to: «Слушать место»
    /// with a whole segment, else «Слушать запись».
    var listenTitle: String {
        text[player.segment?.range != nil ? "polkaPiece.listenPlace" : "polkaRecording.listen"]
    }

    // MARK: - Listening

    /// Play or pause, once the sound is ready. A press on Play is marked for the speed tests up to the player playing
    /// (`play.sound`: the player answers within the press); a press the audio cannot take (a call goes on) says so.
    func play() {
        guard sound == .ready else { return }
        let pressed = player.state == .stopped ? PolkaSpeed.begin(PolkaSpeed.playSound) : nil
        player.apply(.press)
        guard let pressed else { return }
        if player.state == .playing {
            PolkaSpeed.end(PolkaSpeed.playSound, pressed)
        } else {
            show(PolkaPieceSession.Notice(text: text.format("polkaRecording.busy", listenTitle)))
        }
    }

    /// Where the sound is heard, for what is drawn at `frame` (PolkaRecordingFollowing): the player is asked once a
    /// frame and once for each change while the sound stands, however many rows of the wave show it.
    func heard(at frame: Date) -> Int {
        if let read, read.frame == frame, read.moves == moves { return read.heard }
        let heard = player.heard
        read = (frame, moves, heard)
        return heard
    }

    /// A touch of the wave: the sound goes to the moment, and plays on from there when it plays.
    func place(at moment: Int) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.apply(.place(Double(moment)))
        moves += 1
    }

    /// The wave looked where the playing sound is (PolkaRecordingWaveView). A row says the sound's place as it was last
    /// drawn, so while VoiceOver runs this publishes a change with each look and the screen is drawn anew; with no
    /// VoiceOver nothing is published.
    func publishChange(forVoiceOver voiceOver: Bool) {
        if voiceOver { objectWillChange.send() }
    }

    /// VoiceOver's way for a touch: the sound a step later or earlier (`RecordingWave.step`), kept within the recording
    /// by the player.
    func step(later: Bool) {
        place(at: player.heard + (later ? RecordingWave.step : -RecordingWave.step))
    }

    /// «Повтор»: the segment goes round, or the sound plays on past its end.
    func toggleRepeat() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.apply(.cycle)
    }

    /// The speed a step slower or faster (`by` percent), within the player's range.
    func stepTempo(by step: Int) {
        player.tempo.percent += step
    }

    // MARK: - The segment

    /// The segment's start is set and its end is not: the shelf's one button for the edges is «Досюда» (B-145).
    var segmentOpen: Bool {
        player.segment.map { $0.end == nil } ?? false
    }

    /// «Отсюда» or «Досюда», whichever the shelf shows: the edge goes where the sound is at this instant, also while it
    /// plays; with the end the segment goes round at once (the player's rule). A press that follows another at once is
    /// dropped (`RecordingMarkPresses`). VoiceOver hears the segment it made.
    func markEdge() {
        guard presses.counts(at: ProcessInfo.processInfo.systemUptime) else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        let before = player.segment
        if segmentOpen {
            player.markEnd()
        } else {
            player.markStart()
        }
        if let said = placeWords { UIAccessibility.post(notification: .announcement, argument: said.spoken) }
        tellTaken(before)
    }

    /// «Снять выделение»: no segment; the sound stays where it is, and «Повтор» is kept for the next one.
    func clearSegment() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        let before = player.segment
        player.hold(segment: nil)
        tellTaken(before)
    }

    /// A whole segment was taken off, by «Снять выделение» or by «Отсюда» for the next one: a notice with the way back,
    /// as for a place of the notes (kit rules, «Уведомление»). A start alone goes with no words.
    private func tellTaken(_ segment: RecordingSegment?) {
        guard let segment, let end = segment.end, player.segment != segment else { return }
        taken = segment
        let span = text.format("polkaRecording.span", SourceLayers.duration(segment.start), SourceLayers.duration(end))
        show(PolkaPieceSession.Notice(text: text.format("polkaPiece.cleared", span), bringsBack: true))
    }

    /// «Вернуть прежнее»: the segment taken off is the segment again.
    func bringBack() {
        notice = nil
        player.hold(segment: taken)
        taken = nil
    }

    /// The segment in the place block's two lines and for VoiceOver: «с 0:12», «конец ещё не задан» (B-145), or
    /// «0:12–0:26», «отрезок записи» (B-10, B-147); nil with no segment.
    var placeWords: (name: String, detail: String, spoken: String)? {
        guard let segment = player.segment else { return nil }
        let from = SourceLayers.duration(segment.start)
        guard let end = segment.end else {
            let name = text.format("polkaRecording.from", from)
            return (name, text["polkaRecording.endOpen"], text.format("polkaRecording.open.spoken", from))
        }
        let span = text.format("polkaRecording.span", from, SourceLayers.duration(end))
        return (span, text["polkaRecording.segment"], text.format("polkaRecording.segment.spoken", from, SourceLayers.duration(end)))
    }

    // MARK: - What the screen tells

    /// The line under the wave (B-145's hint): what stands in the way of the sound, why it stopped by itself, else what
    /// the next step with the recording is. Nil with a whole segment, which needs no words.
    var hint: String? {
        if let waits = sound.words(text) { return waits.line }
        if let halt = player.halt { return words(halt) }
        guard let segment = player.segment else { return text["polkaRecording.hint"] }
        return segment.end == nil ? text.format("polkaRecording.hint.open", SourceLayers.duration(segment.start)) : nil
    }

    /// Why the sound stopped by itself, in the interface's words: what happened, where the sound waits and what to do.
    private func words(_ halt: RecordingPlayer.Halt) -> String {
        switch halt {
        case .interrupted: return text.format("polkaRecording.interrupted", SourceLayers.duration(player.heard), listenTitle)
        case .ended: return text.format("polkaRecording.ended", listenTitle)
        }
    }

    /// The sound stopped by itself: the line under the wave says why for as long as it is so, and VoiceOver hears it
    /// now. On the next turn of the main queue, when the player has stopped and its place is the one to tell.
    private func say(_ halt: RecordingPlayer.Halt) {
        DispatchQueue.main.async { [weak self] in
            guard let self, player.halt == halt else { return }
            UIAccessibility.post(notification: .announcement, argument: words(halt))
        }
    }

    /// A notice over the shelf for the kit's time (or until closed while VoiceOver runs), and VoiceOver told it.
    func show(_ shown: PolkaPieceSession.Notice) {
        notice = shown
        noticeEnds?.cancel()
        noticeEnds = shown.announce { [weak self] in
            if self?.notice?.id == shown.id { self?.notice = nil }
        }
    }

    #if DEBUG
    /// The screen's state for the UI tests' probe (`ScreensProbe.recording`): where the sound is and the segment in
    /// milliseconds, «Повтор», whether it plays, the speed, and whether the wave is drawn.
    private var probed: ScreensProbe.Recording {
        let segment = player.segment
        let chosen = segment.map { held in "\(held.start)-\(held.end.map { String($0) } ?? "open")" } ?? "none"
        let state = " at=\(player.heard) length=\(player.length) sel=\(chosen) loop=\(player.cycle ? 1 : 0)"
            + " playing=\(player.state == .playing ? 1 : 0) tempo=\(player.tempo.percent) wave=\(wave == nil ? 0 : 1)"
        return ScreensProbe.Recording(piece: piece.id, ready: sound == .ready, state: state)
    }
    #endif
}

extension PolkaRecordingSession.Sound {
    /// What stands in the way of the sound, in the interface's words (brief 4.16, 6.5): `short` for what waits on the
    /// shelf, `line` for under the wave, which says what happened and what to do. Nil when the sound is ready. A file
    /// that could not be read and the iPad's audio that did not start are different troubles with different ways out.
    func words(_ text: UIText) -> (short: String, line: String)? {
        switch self {
        case .ready: return nil
        case .loading: return (text["polkaPiece.soundLoading.short"], text["polkaRecording.loading"])
        case .missing: return (text["polkaRecording.missing.short"], text["polkaRecording.missing"])
        case .failed(.unreadable):
            return (text["polkaRecording.failed.short"], text["polkaLibrary.reason.sound"] + " " + text["polkaLibrary.reason.sound.todo"])
        case .failed(.noSound): return (text["polkaRecording.noAudio.short"], text["polkaRecording.noAudio"])
        }
    }
}
