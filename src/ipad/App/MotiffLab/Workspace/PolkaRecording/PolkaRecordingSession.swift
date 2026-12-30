import Combine
import SwiftUI

/// One open recording on its screen of the kit «Полка» (version 2.0, stage 2; brief 4.13.10; canvas B-145 to B-148,
/// B-118; ZV-01): the sound's player (`RecordingPlayer`, the one owner of the position, the segment, «Цикл» and of how the
/// sound is heard now), the wave read from the sound's copy on this iPad, how it stands on the screen (PolkaRecordingSheet),
/// the recording's bookmarks and sound as music-core keeps them (`RecordingWorkKeeper`, decision record
/// 0042) and what the screen tells. The screen (PolkaRecordingScreen), its wave, its shelf and its panels only draw
/// what this and the player hold and hand the musician's actions in. Its bookmarks are
/// PolkaRecordingBookmarks', what it does with a finger on the wave in PolkaRecordingTouch.swift. A piece opened read-only (a later version's
/// file) plays and takes the sound's settings as any other, keeps no new bookmark, and its file is not written.
@MainActor
final class PolkaRecordingSession: ObservableObject, PolkaRecordingPlacing {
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
    /// The recording on the screen, its id among the piece's originals: the piece's one, or one of a piece with notes.
    let original: String?
    let player = RecordingPlayer()
    /// The recording's bookmarks (saved segments, and marks at a point) and sound as music-core keeps them, with its limits.
    let settings: RecordingWorkKeeper
    let text = UIText.current
    @Published private(set) var sound = Sound.loading
    let bookmarks: PolkaRecordingBookmarks
    /// How loud the recording is along its length; nil until its levels are read, and when they cannot be.
    @Published private(set) var wave: RecordingWave?
    @Published private(set) var notice: PolkaSessionNotice?
    /// How the wave stands on the screen: its rows, how close they are and how far they are scrolled.
    let sheet = PolkaRecordingSheet()
    /// The times the player's state changed or the musician put the sound somewhere. The player publishes no position,
    /// so what shows it (PolkaRecordingFollowing) is drawn anew for each while the sound stands; and the screen's views
    /// observe this session alone, reading the player's state as they are drawn.
    @Published private(set) var moves = 0
    /// Where the sound was heard at the frame last drawn, read from the player once for all that shows it.
    private var read: (frame: Date, moves: Int, heard: Int)?
    /// The whole segment the last press took off, for the notice's «Вернуть».
    private var taken: RecordingSegment?
    /// The segment was touched while it sounds, so its signs show (PolkaRecordingSigns); until the next Play.
    @Published private(set) var signsCalled = false
    /// Whether there is a bookmark before the cursor and after it, as last drawn.
    private var near = (before: false, after: false)
    /// What a finger on the wave does (PolkaRecordingTouch.swift); published, for the player tells nothing as it lifts (E-reccursor-17).
    @Published var drawing: Drawing?
    private var following: Set<AnyCancellable> = []
    /// How long the notice stays.
    private let noticeWait = PolkaNoticeWait()
    private var asked = false
    /// Where the musician stopped in the recording, and how they made it easier to hear, kept on this iPad.
    let left: RecordingLeftPlace
    private let defaults: UserDefaults
    private let balance: RecordingKeptBalance
    /// The keyboard under the wave, the hints to the segment, and how far the recording lies from the piano's tuning.
    let keys = RecordingSoundingKeys()
    let hints = RecordingHints()
    let tuning = PolkaRecordingTuning()

    /// `defaults`: where the place the musician stopped at and «Цикл» are kept; the tests give their own.
    init(piece: OpenPiece, original: String? = nil, defaults: UserDefaults = .standard) {
        ProbeCounts.shared.mark("screen")
        self.piece = piece
        self.original = original ?? piece.recording
        left = RecordingLeftPlace(project: piece.own?.id, original: self.original, player: player, defaults: defaults)
        balance = RecordingKeptBalance(project: piece.own?.id, original: self.original, shaping: player.shaping, defaults: defaults)
        settings = RecordingWorkKeeper(piece: piece, original: self.original, player: player)
        bookmarks = PolkaRecordingBookmarks(piece: piece, settings: settings, player: player, text: text)
        self.defaults = defaults
        bookmarks.screen = self
        player.turnCycle(ViewStates.recordingCycle(in: defaults))
    }

    // MARK: - The sound and the wave

    /// The screen appeared: the sound's copy on this iPad is opened and its levels are read, side by side (the levels as
    /// kept from the last opening, `RecordingLevelsCache`), and it sounds as music-core keeps its settings. The speed
    /// mark of the opening (from the library, or from the piece's notes) ends when Play can answer, or it is known that
    /// it cannot; the wave may come after. A recording whose sound is not on this iPad still has what the piece keeps
    /// of it, its bookmarks, read (E-recsaved-15). Once.
    func appeared() async {
        guard !asked else { return }
        asked = true
        wire()
        await open()
    }

    /// The sound's copy on this iPad opened, the cursor where the musician stopped (`left`); again once a sound
    /// that was not here has been brought back from a file (PolkaRecordingMissingSound). Changes `sound` and `wave`.
    func open() async {
        sound = .loading
        guard let project = piece.own?.id, let original,
              let url = OriginalSounds.file(project: project, original: original) else {
            sound = .missing
            PolkaSpeed.endOpening()
            return await settings.read()
        }
        async let levels = RecordingWave.read(url, every: RecordingWave.fine)
        await player.load(url)
        await settings.read()
        sound = player.failure.map(Sound.failed) ?? .ready
        if sound == .ready {
            let notes = RecordingNotes(url, milliseconds: player.length)
            keys.take(notes)
            hints.take(notes)
            tuning.take(url, milliseconds: player.length)
        }
        if left.open() {
            moves += 1
            sheet.show(player.heard)
        }
        ProbeCounts.shared.mark("sound")
        PolkaSpeed.endOpening()
        wave = await levels
        ProbeCounts.shared.mark("wave")
    }

    /// The screen went: where the musician stopped is kept on this iPad, the sound stops and its audio with it,
    /// and every change made is in the piece's file.
    func disappeared() {
        left.leave()
        keys.rest()
        hints.rest()
        tuning.rest()
        player.shutdown()
        Task { [settings] in await settings.leave() }
    }

    /// The app is no longer the active one, or left the screen: where the musician stopped is kept on this iPad, and
    /// iPadOS gives the time to write every change made.
    func leftActive() {
        left.keep()
        keys.rest()
        hints.rest()
        BackgroundTime.run { [settings] in await settings.save() }
    }

    /// The app is the active one again: the keyboard and the hints go on where they were let go.
    func backActive() {
        keys.wake()
        hints.wake()
    }

    private func wire() {
        // Every change of the player's (a segment set, the sound started or stopped by a press or by itself, «Цикл»)
        // draws the screen anew, on the next turn of the main queue, when the change is made.
        player.objectWillChange.sink { [weak self] _ in self?.moves += 1 }.store(in: &following)
        $moves.dropFirst().sink { [weak self] _ in self?.left.changed() }.store(in: &following)
        player.$halt.compactMap { $0 }.sink { [weak self] halt in self?.say(halt) }.store(in: &following)
        settings.objectWillChange.merge(with: bookmarks.objectWillChange).sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &following)
        #if DEBUG
        ScreensProbe.recording = { [weak self] in self?.probed }
        #endif
    }

    /// Why what needs the sound cannot act: it is being opened, it is not on this iPad, or it could not be read.
    var soundWaits: String? {
        sound.words(text)?.short
    }

    /// What Play is called while the sound stands, the name the screen's texts send the musician to: «Слушать участок»
    /// with the cursor in it, else «Слушать запись».
    var listenTitle: String {
        text[inSegment ? "polkaRecording.segment.listen" : "polkaRecording.listen"]
    }

    /// The cursor stands in the segment, so Play plays it.
    private var inSegment: Bool { wholeSegment?.contains(player.heard) ?? false }

    // MARK: - Listening

    /// Play or pause; the wave goes with the sound that starts (PolkaRecordingSheet).
    func play() {
        press()
        if player.state == .playing { sheet.follow(player.heard) }
    }

    /// Play or pause, once the sound is ready, the wave left as it stands: also for a sound that waited for a finger. A press on Play is marked for the speed tests up to the player playing
    /// (`play.sound`: the player answers within the press); a press the audio cannot take (a call goes on) says so.
    func press() {
        guard sound == .ready else { return }
        signsCalled = false
        let pressed = player.state == .stopped ? PolkaSpeed.begin(PolkaSpeed.playSound) : nil
        player.apply(.press)
        guard let pressed else { return }
        if player.state == .playing {
            PolkaSpeed.end(PolkaSpeed.playSound, pressed)
        } else {
            show(PolkaSessionNotice(text: text["polkaRecording.busy"], detail: text.format("polkaRecording.busy.more", listenTitle)))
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

    /// The page-turner pedal's way forward (kit rules, «Запись: экран»): the segment from its start. Nothing with none.
    func playSegment() {
        guard sound == .ready, let whole = wholeSegment else { return }
        place(at: whole.lowerBound)
        if player.state == .stopped { play() }
    }

    /// A touch of the wave: `place`, and a touch of the segment while it sounds shows its signs.
    func touch(at moment: Int) {
        place(at: moment)
        signsCalled = player.state == .playing && inSegment
    }

    /// The sound goes to the moment, and plays on from there when it plays; the wave shows it.
    func place(at moment: Int) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.apply(.place(Double(moment)))
        sheet.show(player.heard)
        moves += 1
    }

    /// The cursor dragged to a moment (PolkaRecordingTouch.swift): the sound follows it, the stretch under it heard
    /// (the playback model's drag of the cursor, `RecordingScrub`), or, put back (`jump`), goes there unheard; what
    /// shows it is drawn anew.
    func scrub(to moment: Int, jump: Bool = false) {
        player.apply(.drag(.black, to: Double(moment), jump: jump))
        moves += 1
    }

    /// The wave looked where the playing sound is (PolkaRecordingWaveView). A row says the sound's place as it was last
    /// drawn, so while VoiceOver runs this publishes a change with each look and the screen is drawn anew; else only as the
    /// sound passes a bookmark after which an arrow of the bar has another one to go to, or none.
    func publishChange(forVoiceOver voiceOver: Bool) {
        let now = (before: bookmarks.neighbour(after: false) != nil, after: bookmarks.neighbour(after: true) != nil)
        guard voiceOver || now != near else { return }
        near = now
        objectWillChange.send()
    }

    /// VoiceOver's way for a touch and for the cursor dragged: the cursor a tenth of a second later or earlier
    /// (`RecordingSegment.step`; kit rules, 18.12: «края и курсор регулируются, шаг 0,1 с»), kept within the recording
    /// by the player.
    func step(later: Bool) {
        place(at: player.heard + (later ? RecordingSegment.step : -RecordingSegment.step))
    }

    /// VoiceOver's way for two fingers on the wave: closer or farther, and it hears how much a row holds.
    func scale(closer: Bool) {
        UIAccessibility.post(notification: .announcement, argument: text.count("polkaRecording.zoom.seconds", sheet.scale(closer: closer)))
    }

    /// «Цикл» on or off, by the player's rule (`RecordingPlayer.turnCycle`), and kept on this iPad for every recording.
    func toggleCycle() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.turnCycle(!player.cycle)
        ViewStates.keepRecordingCycle(player.cycle, in: defaults)
    }

    // MARK: - The segment

    /// The segment with both its ends, in milliseconds: what Play plays from inside it and the wave tints. Nil with
    /// none and while its end is open.
    var wholeSegment: Range<Int>? {
        guard let segment = player.segment, let end = segment.end, end > segment.start else { return nil }
        return segment.start..<end
    }

    /// The segment's start is set and its end is not: it grows behind the cursor (R-06).
    var segmentOpen: Bool {
        player.segment.map { $0.end == nil } ?? false
    }

    /// The segment as the wave draws it with the cursor at `heard`: a whole one, or one whose end is open from its start
    /// to the cursor, as far as it has grown (kit rules, 18.12: «пока конец не нажат, отрезок растёт за курсором»); a
    /// cursor before the start draws it from the cursor, as an end set there would make it. Nil with none.
    func grown(at heard: Int) -> Range<Int>? {
        guard let segment = player.segment else { return nil }
        if let whole = wholeSegment { return whole }
        let ends = (min(segment.start, heard), max(segment.start, heard))
        return ends.0 < ends.1 ? ends.0..<ends.1 : nil
    }

    /// VoiceOver's way to an edge without the finger: the edge goes where the cursor is at this instant, also while it plays. A start
    /// opens a segment whose end is open; an end closes it at any moment, before the start the two change places
    /// (`RecordingSegment.until`), and the cursor goes to its start. VoiceOver hears the segment it made
    /// (E-reccursor-10, 11).
    func markEdge(_ edge: RecordingSegment.Edge) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        bookmarks.letEdgesGo()
        let before = player.segment
        switch edge {
        case .start: player.markStart()
        case .end: player.markEnd()
        }
        announceSegment()
        tellTaken(before)
    }

    /// VoiceOver hears the segment as it is now, after a press or a finger made it.
    func announceSegment() {
        if let said = placeWords { UIAccessibility.post(notification: .announcement, argument: said.spoken) }
    }

    /// VoiceOver's way to move an edge: a tenth of a second earlier or later, by the player's rule, a bookmark's edge with
    /// it; the wave shows the edge, and VoiceOver hears its new time.
    func nudge(_ edge: RecordingSegment.Edge, later: Bool) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        bookmarks.leadEdges()
        player.nudge(edge, later: later)
        bookmarks.keepEdges()
        guard let moment = moment(of: edge) else { return }
        sheet.show(moment)
        UIAccessibility.post(notification: .announcement, argument: exact(moment))
    }

    /// A handle of the segment dragged along the wave (PolkaRecordingTouch.swift): its edge goes to the moment, as far as
    /// an edge may (`RecordingSegment.moved`: the recording's ends, the least segment from the other edge).
    func moveEdge(_ edge: RecordingSegment.Edge, to moment: Int) {
        guard let segment = player.segment, let stands = self.moment(of: edge) else { return }
        player.hold(segment: segment.moved(edge, by: moment - stands, length: player.length))
    }

    /// Where an edge of the segment stands; nil with no segment, and for an end still open.
    func moment(of edge: RecordingSegment.Edge) -> Int? {
        switch edge {
        case .start: player.segment?.start
        case .end: player.segment?.end
        }
    }

    /// A moment to the tenth of a second, «0:12,4» (B-146): the time of an edge that moves by tenths.
    func exact(_ moment: Int) -> String {
        PolkaWaveLabels.exact(moment, text)
    }

    /// A segment's ends to the tenth of a second, «0:12,4–0:25,8» (R-01; Andrei's answer 2 of 18.12): the one way a
    /// segment of the recording is written in the notices and for VoiceOver, so its ends add up to its length (E-recsaved-16).
    func span(from start: Int, to end: Int) -> String {
        PolkaWaveLabels.span(from: start, to: end, text)
    }

    /// A segment's length to the tenth of a second, «13,4 с» (R-01), counted from its ends as `span` writes them.
    func length(from start: Int, to end: Int) -> String {
        PolkaWaveLabels.length(from: start, to: end, text)
    }

    /// The cross: no segment; the cursor stays where it is, and a bookmark stays kept.
    func clearSegment() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        bookmarks.letEdgesGo()
        let before = player.segment
        player.hold(segment: nil)
        tellTaken(before)
    }

    /// A whole segment was taken off, by its cross or by a new one: a notice with the way back, «Вернуть» (kit rules,
    /// «Сообщение»). A start alone goes with no words, and so does a bookmark, which «Закладки» still has.
    func tellTaken(_ segment: RecordingSegment?) {
        guard let segment, let end = segment.end, player.segment != segment,
              settings.work?.saved(as: segment, length: player.length) == nil else { return }
        taken = segment
        bookmarks.forgetRemoved()
        show(PolkaSessionNotice(text: text.format("polkaPiece.cleared", span(from: segment.start, to: end)), bringsBack: true,
                                backTitle: text["polkaRecording.bringBack"]))
    }

    /// «Вернуть»: the segment taken off is the segment again, or the bookmark removed is back as it was.
    func bringBack() {
        notice = nil
        if !bookmarks.bringBack() { player.hold(segment: taken) }
        taken = nil
    }

    /// The segment in the middle of the bar and for VoiceOver (kit rules, «Участок в панели»): its ends to the tenth of a second
    /// with its length, «0:06,6 – 0:11,6 · 5,0 с», under a bookmark's number and name (`mark`, «2 дальше»); one whose end is
    /// open as far as it has grown behind the cursor at `heard`. Nil with no segment.
    func placeWords(at heard: Int) -> PolkaRecordingRegion.Words? {
        guard let segment = player.segment else { return nil }
        let from = exact(segment.start)
        guard let end = segment.end else {
            let grown = self.grown(at: heard) ?? segment.start..<segment.start
            return .init(detail: ends(from: grown.lowerBound, to: grown.upperBound), spoken: text.format("polkaRecording.open.spoken", from))
        }
        let detail = ends(from: segment.start, to: end)
        guard let current = bookmarks.current else { return .init(detail: detail, spoken: text.format("polkaRecording.segment.spoken", from, exact(end))) }
        let mark = bookmarks.called(current)
        return .init(mark: mark, detail: detail, spoken: text.format("polkaRecording.segment.named.spoken", mark, from, exact(end)))
    }

    private func ends(from start: Int, to end: Int) -> String {
        text.format("polkaRecording.segment.words", exact(start), exact(end), length(from: start, to: end))
    }

    /// The segment's words with the cursor where the player has it now.
    var placeWords: PolkaRecordingRegion.Words? {
        placeWords(at: player.heard)
    }

    // MARK: - What the screen tells

    /// The line under the wave: only what stands in the way of the sound, and that something else took it. How to use the screen is not
    /// said there (canvas ZV-01).
    var hint: String? {
        sound.words(text)?.line ?? (player.halt == .interrupted ? player.halt.map(words) : nil)
    }

    /// Why the sound stopped by itself, in the interface's words: what happened, where the sound waits and what to do.
    private func words(_ halt: RecordingPlayer.Halt) -> String {
        switch halt {
        case .interrupted: return text.format("polkaRecording.interrupted", SourceLayers.duration(player.heard), listenTitle)
        case .ended: return text.format(inSegment ? "polkaRecording.segment.ended" : "polkaRecording.ended", listenTitle)
        }
    }

    /// The sound stopped by itself: VoiceOver hears why now. On the next turn of the main queue, when the player has stopped and its place is the one to tell.
    private func say(_ halt: RecordingPlayer.Halt) {
        DispatchQueue.main.async { [weak self] in
            guard let self, player.halt == halt else { return }
            UIAccessibility.post(notification: .announcement, argument: words(halt))
        }
    }

    /// A notice on the recording's strip for the kit's time (or until another while VoiceOver runs), and VoiceOver told it.
    func show(_ shown: PolkaSessionNotice) {
        notice = shown
        noticeWait.begin(shown) { [weak self] in
            if self?.notice?.id == shown.id { self?.notice = nil }
        }
    }

    #if DEBUG
    /// The screen's state for the UI tests' probe (`ScreensProbe.recording`): where the sound is and the segment in
    /// milliseconds, «Цикл», whether it plays, the speed, whether the wave is drawn, the milliseconds of a row
    /// and where the rows that show start, the sound as it is heard: the semitones, the cents and what is
    /// brought out, whether the keyboard shows, and what is kept: the saved segments and the marks, counted.
    private var probed: ScreensProbe.Recording {
        let segment = player.segment
        let chosen = segment.map { held in "\(held.start)-\(held.end.map { String($0) } ?? "open")" } ?? "none"
        let state = " at=\(player.heard) length=\(player.length) sel=\(chosen) loop=\(player.cycle ? 1 : 0)"
            + " playing=\(player.state == .playing ? 1 : 0) tempo=\(player.tempo.percent) wave=\(wave == nil ? 0 : 1)"
            + " row=\(sheet.layout.rows.rowLength) from=\(Int(sheet.shown?.lowerBound ?? 0)) pitch=\(player.shaping.semitones)/\(player.shaping.cents)"
            + " eq=\(player.shaping.tone.value) bass=\(player.shaping.bassUp ? 1 : 0) keys=\(keys.shown ? 1 : 0)"
            + " kept=\(settings.work?.segmentCount ?? 0)/\(settings.work?.markCount ?? 0)"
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
