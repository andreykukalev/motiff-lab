import Combine
import SwiftUI

/// One open recording on its screen of the kit «Полка» (version 2.0, stage 2; brief 4.13.10; canvas B-145 to B-148,
/// B-118): the sound's player (`RecordingPlayer`, the one owner of the position, the segment, «Повтор» and of how the
/// sound is heard now), the wave read from the sound's copy on this iPad, how close it is drawn (`RecordingWaveZoom`),
/// the recording's saved segments, marks and sound as music-core keeps them (`RecordingWorkKeeper`, decision record
/// 0042) and what the screen tells. The screen (PolkaRecordingScreen), its wave, its shelf and its panels only draw
/// what this and the player hold and hand the musician's actions in. What it does with the saved segments and marks
/// and with a segment drawn by a finger is in PolkaRecordingSaved.swift. A piece opened read-only (a later version's
/// file) plays and takes the sound's settings as any other, keeps no new segment or mark, and its file is not written.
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
    /// The recording on the screen, its id among the piece's originals: the piece's one, or one of a piece with notes.
    let original: String?
    let player = RecordingPlayer()
    /// The recording's saved segments, marks and sound as music-core keeps them, with its limits («Отрезки записи»,
    /// B-148; «Звук записи», B-147).
    let settings: RecordingWorkKeeper
    let text = UIText.current
    @Published private(set) var sound = Sound.loading
    /// How loud the recording is along its length; nil until its levels are read, and when they cannot be.
    @Published private(set) var wave: RecordingWave?
    @Published private(set) var notice: PolkaSessionNotice?
    /// The whole strip, thin or open (PolkaStripModel): Play closes it.
    let strip = PolkaStripModel()
    /// The rows of the whole recording in view, as a stretch of it: the wave's view tells it (`sawRows`).
    @Published private(set) var rowsInView: Range<Int>?
    /// The moment the open strip was last touched at, which the rows bring into view.
    @Published private(set) var wanted: Int?
    /// The wave drawn close (B-146); nil for the whole recording in rows.
    @Published private(set) var zoom: RecordingWaveZoom?
    /// The width of a row of the wave as last laid out, the wave's view's to tell: what a row drawn close shows is
    /// counted from it.
    var rowWidth: Double = 0
    /// The times the player's state changed or the musician put the sound somewhere. The player publishes no position,
    /// so what shows it (PolkaRecordingFollowing) is drawn anew for each while the sound stands; and the screen's views
    /// observe this session alone, reading the player's state as they are drawn.
    @Published private(set) var moves = 0
    /// Where the sound was heard at the frame last drawn, read from the player once for all that shows it.
    private var read: (frame: Date, moves: Int, heard: Int)?
    /// The presses of «Отсюда» and of «Досюда» that count, each edge's apart.
    private var presses: [RecordingSegment.Edge: RecordingMarkPresses] = [:]
    /// The whole segment the last press took off, or the saved segment or mark the last removal took, for the
    /// notice's «Вернуть»: one of the two, the one the notice shown tells of.
    var taken: RecordingSegment?
    var removed: RecordingWorkAnswer.Segment?
    /// The mark the notice shown offers to name («Назвать метку»), with the notice it is offered by.
    var offered: (by: UUID, mark: RecordingWorkAnswer.Segment)?
    /// The name asked for (PolkaRecordingNaming, over the screen): of a segment being saved, or of an entry kept.
    @Published var naming: Naming?
    /// The presses of «Метка» that count, as those of «Отсюда» and «Досюда» (`RecordingMarkPresses`).
    var markPresses = RecordingMarkPresses()
    /// A finger held on the wave and moved draws a segment (PolkaRecordingSaved.swift); nil while none does.
    var drawing: Drawing?
    private var following: Set<AnyCancellable> = []
    /// How long the notice stays; the screen tells it when the notice's (i) is opened or closed.
    let noticeWait = PolkaNoticeWait()
    private var asked = false
    /// Where the place the musician stopped at is kept (`ViewStates.recordingPlace`); the tests give their own.
    private let defaults: UserDefaults

    /// The whole recording's scale and the closest (B-145's second, B-146's bars).
    static let scales = RecordingWaveZoom.Scales(whole: PolkaMeasure.waveSecondWidth, barStep: PolkaMeasure.waveCloseBarStep)

    init(piece: OpenPiece, original: String? = nil, defaults: UserDefaults = .standard) {
        ProbeCounts.shared.mark("screen")
        self.piece = piece
        self.original = original ?? piece.recording
        self.defaults = defaults
        settings = RecordingWorkKeeper(piece: piece, original: self.original, player: player)
    }

    // MARK: - The sound and the wave

    /// The screen appeared: the sound's copy on this iPad is opened and its levels are read, side by side (the levels as
    /// kept from the last opening, `RecordingLevelsCache`), and it sounds as music-core keeps its settings. The speed
    /// mark of the opening (from the library, or from the piece's notes) ends when Play can answer, or it is known that
    /// it cannot; the wave may come after. A recording whose sound is not on this iPad still has what the piece keeps
    /// of it, its saved segments and marks, read (E-recsaved-15). Once.
    func appeared() async {
        guard !asked else { return }
        asked = true
        wire()
        await open()
    }

    /// The sound's copy on this iPad opened, the cursor where the musician stopped (`returnToKeptPlace`); again once a
    /// sound that was not here has been brought back from a file (PolkaRecordingMissingSound). Changes `sound` and `wave`.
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
        returnToKeptPlace()
        ProbeCounts.shared.mark("sound")
        PolkaSpeed.endOpening()
        wave = await levels
        ProbeCounts.shared.mark("wave")
    }

    /// The screen went: where the musician stopped is kept on this iPad (`keepPlace`), the sound stops and its audio
    /// with it, and the piece's file is written with the sound's settings as changed.
    func disappeared() {
        keepPlace()
        player.shutdown()
        Task { [settings] in await settings.save() }
    }

    /// The app left the screen: where the musician stopped is kept on this iPad and the piece's file is written, in the
    /// time iPadOS gives for it.
    func wentToBackground() {
        keepPlace()
        BackgroundTime.run { [settings] in await settings.save() }
    }

    // MARK: - Where the musician stopped (Andrei's answer 4 of 18.12)

    /// Where the musician stopped in this recording, as this iPad keeps it (`ViewStates.recordingPlace`): a recording
    /// alone or one of a piece with notes, each its own; nil with none kept.
    var keptPlace: Int? {
        guard let project = piece.own?.id, let original else { return nil }
        return ViewStates.recordingPlace(project, original, in: defaults)
    }

    /// Writes where the cursor is to this iPad (`ViewStates.keepRecordingPlace`), once the sound was opened; the
    /// recording heard to its end keeps its start, where it opens again (E-recscreen-33).
    func keepPlace() {
        guard sound == .ready, let project = piece.own?.id, let original else { return }
        let heard = player.heard
        ViewStates.keepRecordingPlace(heard < player.length ? heard : 0, project, original, in: defaults)
    }

    /// The recording opens where the musician stopped, as the notes open at their resume point: the cursor at the kept
    /// place, paused, its row brought into view; with none kept, or one at or past the recording's end (a shorter
    /// sound brought in its place), at 0:00 (E-recscreen-33). Changes the player's position and `moves`.
    private func returnToKeptPlace() {
        guard sound == .ready, let kept = keptPlace, kept > 0, kept < player.length else { return }
        player.apply(.place(Double(kept)))
        moves += 1
    }

    private func wire() {
        // Every change of the player's (a segment set, the sound started or stopped by a press or by itself, «Повтор»)
        // draws the screen anew, on the next turn of the main queue, when the change is made.
        player.objectWillChange.sink { [weak self] _ in self?.moves += 1 }.store(in: &following)
        player.$halt.compactMap { $0 }.sink { [weak self] halt in self?.say(halt) }.store(in: &following)
        settings.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &following)
        // The strip opened or closed: what stands over the wave's foot stands over the open strip.
        strip.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &following)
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
        text[wholeSegment != nil ? "polkaPiece.listenPlace" : "polkaRecording.listen"]
    }

    // MARK: - Listening

    /// Play or pause, once the sound is ready. A press on Play is marked for the speed tests up to the player playing
    /// (`play.sound`: the player answers within the press); a press the audio cannot take (a call goes on) says so.
    func play() {
        guard sound == .ready else { return }
        let pressed = player.state == .stopped ? PolkaSpeed.begin(PolkaSpeed.playSound) : nil
        player.apply(.press)
        if player.state == .playing { strip.take(.play) }
        bringIntoView(player.heard)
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

    /// A touch of the wave: the sound goes to the moment, and plays on from there when it plays; a row drawn close
    /// goes with it.
    func place(at moment: Int) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.apply(.place(Double(moment)))
        bringIntoView(player.heard)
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
    /// drawn, so while VoiceOver runs this publishes a change with each look and the screen is drawn anew; with no
    /// VoiceOver nothing is published.
    func publishChange(forVoiceOver voiceOver: Bool) {
        if voiceOver { objectWillChange.send() }
    }

    /// VoiceOver's way for a touch and for the cursor dragged: the cursor a tenth of a second later or earlier
    /// (`RecordingSegment.step`; kit rules, 18.12: «края и курсор регулируются, шаг 0,1 с»), kept within the recording
    /// by the player.
    func step(later: Bool) {
        place(at: player.heard + (later ? RecordingSegment.step : -RecordingSegment.step))
    }

    /// «Повтор»: the segment goes round, or the sound plays on past its end.
    func toggleRepeat() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.apply(.cycle)
    }

    // MARK: - The wave drawn close (B-146)

    var canZoomCloser: Bool {
        RecordingWaveZoom.canCloser(than: zoom, Self.scales)
    }

    /// «Растянуть запись»: a step closer; from the whole recording a whole segment is shown close at once.
    func zoomCloser() {
        PolkaSpeed.untilDrawn(PolkaSpeed.zoom)
        zoom = RecordingWaveZoom.closer(than: zoom, segment: wholeSegment, moment: player.heard, width: rowWidth, Self.scales)
    }

    /// «Показать больше записи»: a step back, from the first to the whole recording.
    func zoomFarther() {
        PolkaSpeed.untilDrawn(PolkaSpeed.zoom)
        zoom = zoom?.farther(Self.scales)
    }

    /// «Вся запись»: the whole recording in rows again.
    func showWhole() {
        PolkaSpeed.untilDrawn(PolkaSpeed.zoom)
        zoom = nil
    }

    /// Two fingers spread or brought together over the wave, from the scale the pinch began at; from the whole
    /// recording a spread shows it close about the segment, else about the sound.
    func pinch(from scale: Double, by spread: Double) {
        // Two fingers zoom: what the first of them began to draw, scrub or move is taken back (E-reccursor-13).
        if drawing != nil { endDraw(cancelled: true) }
        let about = wholeSegment.map { ($0.lowerBound + $0.upperBound) / 2 } ?? player.heard
        let pinched = (zoom ?? RecordingWaveZoom(secondWidth: Self.scales.whole, centre: about)).pinched(from: scale, by: spread, Self.scales)
        zoom = zoom == nil ? pinched.settled(Self.scales) : pinched
    }

    /// The pinch ended: brought back to the whole recording's scale, the wave is in rows again.
    func endPinch() {
        zoom = zoom?.settled(Self.scales)
    }

    /// A finger dragged along the row drawn close, from the zoom the drag began at.
    func drag(from began: RecordingWaveZoom, by points: Double) {
        zoom = began.dragged(by: points, width: rowWidth, length: player.length)
    }

    /// Whether the sound is in the row drawn close (in the whole recording's rows the wave's view knows which it shows).
    var soundInView: Bool {
        zoom?.holds(player.heard, width: rowWidth, length: player.length) ?? true
    }

    /// The stretch of the recording on the screen, for the strip's window: the row drawn close, else the rows in view.
    var stretchInView: Range<Int>? {
        zoom.map { $0.rows(width: rowWidth, length: player.length).range(of: 0) } ?? rowsInView
    }

    /// The rows of the whole recording in view changed (the wave's view, their one teller). Changes `rowsInView`.
    func sawRows(_ stretch: Range<Int>?) {
        if stretch != rowsInView { rowsInView = stretch }
    }

    /// A touch of the open strip's track: that moment comes onto the screen, in the row drawn close or among the rows;
    /// the cursor and the segment stay. Changes `zoom` or `wanted`.
    func show(moment: Int) {
        if zoom != nil { bringIntoView(moment) } else { wanted = moment }
    }

    /// The row drawn close pages on to the sound (the wave's following, «Вернуться к игре»).
    func followSound() {
        bringIntoView(player.heard)
    }

    /// The row drawn close moved to show a moment it does not. Changes `zoom`.
    func bringIntoView(_ moment: Int) {
        guard let zoom else { return }
        let next = zoom.following(moment, width: rowWidth, length: player.length)
        if next != zoom { self.zoom = next }
    }

    /// What the line over the wave says of how much is on the screen: «На экране 18 секунд записи.», or that it is all.
    var zoomWords: String {
        guard let zoom else { return text["polkaRecording.zoom.whole"] }
        return text.count("polkaRecording.zoom.seconds", zoom.seconds(width: rowWidth, length: player.length))
    }

    /// VoiceOver hears how much of the recording is on the screen now: the wave's views call it after a button of
    /// the line over the wave and after a pinch has changed it.
    func announceZoom() {
        UIAccessibility.post(notification: .announcement, argument: zoomWords)
    }

    // MARK: - The segment

    /// The segment with both its ends, in milliseconds: what Play plays, «Повтор» repeats and the wave tints. Nil with
    /// none and while its end is open.
    var wholeSegment: Range<Int>? {
        guard let segment = player.segment, let end = segment.end, end > segment.start else { return nil }
        return segment.start..<end
    }

    /// The segment's start is set and its end is not: it grows behind the cursor and «Досюда» is lit (R-06).
    var segmentOpen: Bool {
        player.segment.map { $0.end == nil } ?? false
    }

    /// The segment as the wave draws it with the cursor at `heard`: a whole one, or one whose end is open from its start
    /// to the cursor, as far as it has grown (kit rules, 18.12: «пока конец не нажат, отрезок растёт за курсором»); a
    /// cursor before the start draws it from the cursor, as «Досюда» there would make it. Nil with none.
    func grown(at heard: Int) -> Range<Int>? {
        guard let segment = player.segment else { return nil }
        if let whole = wholeSegment { return whole }
        let ends = (min(segment.start, heard), max(segment.start, heard))
        return ends.0 < ends.1 ? ends.0..<ends.1 : nil
    }

    /// «Отсюда» or «Досюда» (kit rules, 18.12; R-06): the edge goes where the cursor is at this instant, also while it
    /// plays. «Отсюда» starts a segment whose end is open; «Досюда» sets the end at any moment, before the start the two
    /// change places (`RecordingSegment.until`), and the segment goes round at once (the player's rule). A press of an
    /// edge that follows its last at once is dropped (`RecordingMarkPresses`, E-recscreen-5). VoiceOver hears the segment it
    /// made (E-reccursor-10, 11).
    func markEdge(_ edge: RecordingSegment.Edge) {
        guard presses[edge, default: RecordingMarkPresses()].counts(at: ProcessInfo.processInfo.systemUptime) else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        let before = player.segment
        switch edge {
        case .start: player.markStart()
        case .end: player.markEnd()
        }
        bringIntoView(player.heard)
        announceSegment()
        tellTaken(before)
    }

    /// What «Отсюда» or «Досюда» does with the cursor at `heard`, for VoiceOver's hint (R-06: «Начало отрезка в 0:16,2,
    /// где курсор»).
    func edgeHint(_ edge: RecordingSegment.Edge, at heard: Int) -> String {
        text.format(edge == .start ? "polkaRecording.fromHere.hint" : "polkaRecording.untilHere.hint", exact(heard))
    }

    /// VoiceOver hears the segment as it is now, after a press or a finger made it.
    func announceSegment() {
        if let said = placeWords { UIAccessibility.post(notification: .announcement, argument: said.spoken) }
    }

    /// «Чуть раньше» or «Чуть позже» (B-146): an edge a tenth of a second earlier or later, by the player's rule; the
    /// row drawn close keeps the edge in view, and VoiceOver hears its new time.
    func nudge(_ edge: RecordingSegment.Edge, later: Bool) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.nudge(edge, later: later)
        guard let moment = moment(of: edge) else { return }
        bringIntoView(moment)
        UIAccessibility.post(notification: .announcement, argument: exact(moment))
    }

    /// A handle of the segment dragged along the wave (PolkaRecordingTouch.swift): its edge goes to the moment, as far as
    /// an edge may (`RecordingSegment.moved`: the recording's ends, the least segment from the other edge).
    func moveEdge(_ edge: RecordingSegment.Edge, to moment: Int) {
        guard let segment = player.segment, let stands = self.moment(of: edge) else { return }
        player.hold(segment: segment.moved(edge, by: moment - stands, length: player.length))
    }

    /// Whether an edge of a whole segment has room to go a step earlier or later (E-recloop-4: the recording's ends,
    /// and the least segment from the other edge).
    func canNudge(_ edge: RecordingSegment.Edge, later: Bool) -> Bool {
        guard wholeSegment != nil, let segment = player.segment else { return false }
        return segment.moved(edge, by: later ? RecordingSegment.step : -RecordingSegment.step, length: player.length) != segment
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
    /// segment of the recording is written, on the shelf, in «Отрезки» and its dialogs, in the notices and for
    /// VoiceOver, so its ends add up to its length (E-recsaved-16).
    func span(from start: Int, to end: Int) -> String {
        PolkaWaveLabels.span(from: start, to: end, text)
    }

    /// A segment's length to the tenth of a second, «13,4 с» (R-01), counted from its ends as `span` writes them.
    func length(from start: Int, to end: Int) -> String {
        PolkaWaveLabels.length(from: start, to: end, text)
    }

    /// «Снять выделение»: no segment; the sound stays where it is, and «Повтор» is kept for the next one.
    func clearSegment() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        let before = player.segment
        player.hold(segment: nil)
        tellTaken(before)
    }

    /// A whole segment was taken off, by «Снять выделение», by «Отсюда» for the next one or by a new one drawn: a notice
    /// with the way back, «Вернуть» (kit rules, «Уведомление»; «Запись: отрезок, курсор, скорость»). A start
    /// alone goes with no words, and so does a saved segment, which «Отрезки» still has.
    func tellTaken(_ segment: RecordingSegment?) {
        guard let segment, let end = segment.end, player.segment != segment,
              settings.work?.saved(as: segment, length: player.length) == nil else { return }
        taken = segment
        removed = nil
        show(PolkaSessionNotice(text: text.format("polkaPiece.cleared", span(from: segment.start, to: end)), bringsBack: true,
                                backTitle: text["polkaRecording.bringBack"]))
    }

    /// «Вернуть»: the segment taken off is the segment again, or the saved segment or mark removed is back
    /// in «Отрезки» as it was.
    func bringBack() {
        notice = nil
        if let removed {
            restore(removed)
        } else {
            player.hold(segment: taken)
        }
        taken = nil
        removed = nil
    }

    /// The segment in the place block's two lines and for VoiceOver, its ends to the tenth of a second (Andrei's answer
    /// 2 of 18.12): its length over its ends, «13,4 с», «0:12,4–0:25,8» (R-01, R-06: so they fit the block's one width),
    /// one whose end is open as far as it has grown behind the cursor at `heard` (R-06: «5,4 с», «0:41,6–0:47,0»; B-145's
    /// «конец ещё не задан» did not fit, B5 of the 1.22 screen check), which VoiceOver hears as «с 0:41,6, конец не
    /// задан» (B-145 of 22.12); a saved segment with a name by its name over its ends (B-148: «тема», «0:12,4–0:25,8»), `named`, which the
    /// block writes in the musician's hand; nil with no segment.
    func placeWords(at heard: Int) -> (name: String, detail: String, spoken: String, named: Bool)? {
        guard let segment = player.segment else { return nil }
        let from = exact(segment.start)
        guard let end = segment.end else {
            let grown = self.grown(at: heard) ?? segment.start..<segment.start
            return (length(from: grown.lowerBound, to: grown.upperBound), span(from: grown.lowerBound, to: grown.upperBound),
                    text.format("polkaRecording.open.spoken", from), false)
        }
        let ends = span(from: segment.start, to: end)
        if let name = current?.name {
            return (name, ends, text.format("polkaRecording.segment.named.spoken", name, from, exact(end)), true)
        }
        return (length(from: segment.start, to: end), ends, text.format("polkaRecording.segment.spoken", from, exact(end)), false)
    }

    /// The place block's words with the cursor where the player has it now.
    var placeWords: (name: String, detail: String, spoken: String, named: Bool)? {
        placeWords(at: player.heard)
    }

    // MARK: - What the screen tells

    /// The line under the wave (B-145's hint): what stands in the way of the sound, why it stopped by itself, else what
    /// the next step with the recording is; that «Повтор» and the speed work without notes only where the piece has
    /// none (brief 4.13.9; the stage 2 screens check, S10). Nil with a whole segment, which needs no words: its edges'
    /// cards say theirs (PolkaRecordingEdges).
    var hint: String? {
        if let waits = sound.words(text) { return waits.line }
        if let halt = player.halt { return words(halt) }
        guard let segment = player.segment else {
            return text[piece.recording != nil ? "polkaRecording.hint" : "polkaRecording.hint.withNotes"]
        }
        return segment.end == nil ? text.format("polkaRecording.hint.open", exact(segment.start)) : nil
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
    func show(_ shown: PolkaSessionNotice) {
        notice = shown
        noticeWait.begin(shown) { [weak self] in
            if self?.notice?.id == shown.id { self?.notice = nil }
        }
    }

    #if DEBUG
    /// The screen's state for the UI tests' probe (`ScreensProbe.recording`): where the sound is and the segment in
    /// milliseconds, «Повтор», whether it plays, the speed, whether the wave is drawn, the milliseconds a row drawn
    /// close shows (0 for the whole recording), the sound as it is heard: the pause between laps, the semitones
    /// and the cents, and what is kept: the saved segments and the marks, counted.
    private var probed: ScreensProbe.Recording {
        let segment = player.segment
        let chosen = segment.map { held in "\(held.start)-\(held.end.map { String($0) } ?? "open")" } ?? "none"
        let state = " at=\(player.heard) length=\(player.length) sel=\(chosen) loop=\(player.cycle ? 1 : 0)"
            + " playing=\(player.state == .playing ? 1 : 0) tempo=\(player.tempo.percent) wave=\(wave == nil ? 0 : 1)"
            + " zoom=\(zoom?.span(width: rowWidth) ?? 0) pause=\(player.lapPause) pitch=\(player.semitones)/\(player.cents)"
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
