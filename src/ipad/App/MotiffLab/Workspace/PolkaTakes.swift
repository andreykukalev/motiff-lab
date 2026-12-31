import Combine
import SwiftUI

/// «Записать себя» on the piece screen (2.0 stage 3; brief 4.9.6; behavior.ru.md, part 10; canvas TL-02, O-03):
/// the musician's own playing recorded with the iPad's microphone after a count while «Отсчёт» is on, in one take with whatever pauses (`TakeRun`),
/// kept on this iPad only (PolkaTakeList) and heard again (PolkaTakeSound).
/// A take belongs to the stretch it was begun at and shows there and at every place that holds that stretch whole; with no place chosen it is recorded
/// from the cursor to «Стоп», and every take of the piece shows. The
/// new one and the one before it of the place's own stretch are heard one after the other; a take can be compared with
/// the notes' sound (the take, then the place). A take being recorded and the notes' sound know nothing of each other but this: the notes stop as it is begun, sound
/// from its start with «Играть со звуком» on (`TakeSwitch.withSound`), and stop with its «Стоп». Nothing is rated, counted or
/// compared by the app, and nothing here writes the piece's file. A take begun while the metronome clicks keeps what
/// it clicked (`TakeClick`).
/// Not here: the views (PolkaTakesContents, PolkaTakePlaque), the microphone, the files.
@MainActor
final class PolkaTakes: ObservableObject {
    /// Why a take was not recorded, kept or heard, for the panel to word with the way on.
    enum Problem: Equatable {
        /// The microphone is not allowed: «Открыть Настройки».
        case denied
        /// The recording did not start or go on, or nothing was recorded.
        case failed
        /// The take could not be kept on this iPad now.
        case notKept
        /// A take's sound cannot be read.
        case unreadable
    }

    /// Where a take is recorded: a stretch in whole ticks, empty where only its start is known, and the page of a PDF or the
    /// segment of a recording, in its milliseconds.
    struct Spot: Equatable {
        var span: Range<Int>
        var page: Int?
        var moments: Range<Int>?
    }

    /// The take ended from the plaque, which offers to hear it; `kept` once it can be heard.
    struct Made: Equatable {
        let take: Take
        var kept: Bool
    }

    let list: PolkaTakeList
    let sound = PolkaTakeSound()
    /// The take being counted or recorded; its changes are told as this model's own, as the list's and the sound's are.
    let run = TakeRun(recorder: WalkMicrophone.asked)
    @Published private(set) var problem: Problem?
    @Published private(set) var made: Made?
    /// Its card is in view and shows what goes wrong; else that is told at once (PolkaAwayTold). The screen's (PolkaTakePlaqueReader).
    var listed = false
    /// Stops the notes' sound, and plays the notes from a tick, or the chosen place from its start (nil): the session's.
    var stopNotes: () -> Void = {} { didSet { sound.stopNotes = stopNotes } }
    var playNotes: (_ tick: Double?) -> Void = { _ in }
    /// The count to a take from a tick, at the metronome's beats a minute where it clicks; nil without one.
    var count: @MainActor (_ tick: Double, _ beatsPerMinute: Int?) -> CountInReport? = { _, _ in nil }
    /// Where a take is recorded with no place chosen: from the cursor, or over the page open.
    var open: @MainActor () -> Spot = { Spot(span: 0..<0) }
    /// Tells of a take deleted, with its way back.
    var tell: (Take) -> Void = { _ in }

    /// The chosen place in whole ticks.
    private var place: Range<Int>?
    /// The take on its way, from the start asked for; where it is and its number once its first note is due.
    private var going: Take?
    /// «Ещё раз»: where with no place chosen the take is recorded instead of `open`.
    private var asBefore: Spot?
    private var following: Set<AnyCancellable> = []

    init(store: TakesStore = .standard) {
        list = PolkaTakeList(store: store)
        run.objectWillChange.merge(with: list.objectWillChange, sound.objectWillChange).sink { [weak self] in self?.objectWillChange.send() }.store(in: &following)
        sound.file = { [list] in list.sound(of: $0) }
        sound.unreadable = { [weak self] in self?.problem = .unreadable }
        run.count = { [weak self] beatsPerMinute in
            guard let self, self.spot.page == nil else { return nil }
            return self.count(Double(self.spot.span.lowerBound), beatsPerMinute)
        }
        run.file = { [weak self, temporary = run.file] in
            guard let self else { return temporary() }
            let take = Take(id: UUID().uuidString, onset: 0, end: 0, recorded: Date(), milliseconds: 0)
            self.going = take
            return self.list.prepare(take.id) ?? temporary()
        }
        run.enters = { [weak self] in self?.began() }
    }

    /// What follows the place: the musician's, never a line a tool took by itself (PolkaToolsLine). Once, from the session's `wire`.
    func wire(piece: OpenPiece, score: ScoreController) {
        list.open(TryFirstMemory.project(of: piece))
        score.selectionModel.$chosenPlace.map { $0.map(Self.ticks) }.removeDuplicates()
            .sink { [weak self] in self?.placeChanged(to: $0) }.store(in: &following)
    }

    /// The takes of a piece that is only a PDF, which has no bars to tell a place by: each belongs to the `page` open as it was begun. Once, from
    /// the PDF's session.
    func wire(pdf piece: OpenPiece, page: @escaping @MainActor () -> Int) {
        list.open(TryFirstMemory.project(of: piece))
        open = { Spot(span: 0..<0, page: page()) }
    }

    /// The takes made beside one recording of the piece (PolkaRecordingTurns), a list of their own: each belongs to the `segment` there was as it
    /// began. Once, from the recording's session.
    func wire(recording original: String, of piece: OpenPiece, segment: @escaping @MainActor () -> Range<Int>?) {
        list.open(TryFirstMemory.project(of: piece).map { TakesStore.recording(original, of: $0) })
        open = { Spot(span: 0..<0, moments: segment()) }
    }

    /// A place's start and end in whole ticks, as a take keeps them.
    nonisolated static func ticks(of place: Range<Double>) -> Range<Int> {
        let start = Int(place.lowerBound.rounded())
        return start..<max(start, Int(place.upperBound.rounded()))
    }

    // MARK: - What the panel reads

    /// The piece's key in the store; nil for a view shown over the piece, which keeps no takes.
    var piece: String? { list.piece }
    /// The take that sounds now, by its id.
    var playing: String? { sound.playing }
    /// A take is on, going or standing; and a count goes before one: nothing is recorded yet.
    var recording: Bool { run.taking }
    var counting: Bool { run.stage == .counting }

    /// The takes of the chosen place and of the stretches inside it, or with no place every take of the piece, the newest first.
    var takes: [Take] { Self.shown(list.all, at: place) }

    nonisolated static func shown(_ takes: [Take], at place: Range<Int>?) -> [Take] {
        guard let place else { return takes }
        return takes.filter { $0.lies(within: place) }
    }

    /// The two takes «Новый и прежний подряд» plays, the newest first; nil with fewer than two of the place's stretch.
    var newAndPrevious: [Take]? {
        Self.newAndPrevious(of: takes, at: place)
    }

    /// The takes as the panel lists them: the place's own, then those of the stretches inside it; with no place, all of them the second.
    var groups: (own: [Take], inside: [Take]) {
        Self.groups(of: takes, at: place)
    }

    /// `takes` in the panel's two groups, each in the order given (the newest first): those played at exactly `place`,
    /// its start and its end, and those of any other stretch, which lie inside it (Andrei's answer 1 of 22.12).
    nonisolated static func groups(of takes: [Take], at place: Range<Int>?) -> (own: [Take], inside: [Take]) {
        let own = takes.filter { $0.onset == place?.lowerBound && $0.end == place?.upperBound }
        return (own, takes.filter { taken in !own.contains { $0.id == taken.id } })
    }

    /// The newest two of `takes` (the newest first) that were played at exactly `place` (brief 4.9.6: «прежний дубль
    /// той же фразы»; kit rules 108: «подряд играют только записи одного и того же места»): a take of a stretch inside
    /// the place is listed under it but never heard as one of the two (E-rule19-1). Nil with fewer than two.
    nonisolated static func newAndPrevious(of takes: [Take], at place: Range<Int>?) -> [Take]? {
        let same = groups(of: takes, at: place).own
        return same.count > 1 ? Array(same.prefix(2)) : nil
    }

    // MARK: - Recording

    private var spot: Spot { place.map { Spot(span: $0) } ?? asBefore ?? open() }

    /// The record button: starts a take of the chosen place or from the cursor, after the count while «Отсчёт» is on; pressed during the
    /// count it cancels it, then it stops and keeps the take, and the notes' sound stops with it. The first time the iPad asks for the microphone.
    func toggleRecording() {
        switch run.stage {
        case .none: Task { await start() }
        case .preparing, .counting: run.cancel()
        case .recording, .paused: stop()
        }
    }

    /// «Стоп» of the plaque, which then offers the take; the count goes as by the button.
    func stopOnPlaque() {
        if recording { stop(offered: true) } else { toggleRecording() }
    }

    /// «Пауза» and «Продолжить»: the same take goes on.
    func togglePause() {
        if case .paused = run.stage {
            problem = run.goOn() ? nil : .failed
        } else {
            run.pause()
        }
    }

    /// «Ещё раз» of the plaque: at the place chosen now, else where the take it offers began.
    func again() {
        let before = made.map { Spot(span: $0.take.onset..<$0.take.end, page: $0.take.page, moments: $0.take.moments) }
        Task { await start(as: before) }
    }

    /// Stops the notes' sound and a take that sounds.
    private func start(as before: Spot? = nil) async {
        await list.opened()
        guard piece != nil, run.stage == .none else { return }
        asBefore = before
        sound.stop()
        stopNotes()
        (problem, made) = (nil, nil)
        if let refused = await run.start() { problem = refused == .denied ? .denied : .failed }
    }

    /// The first note is due: the take is of the place chosen now, and what it is goes to its file; then the notes come in, which move the cursor, with
    /// «Играть со звуком» on.
    private func began() {
        guard var take = going else { return }
        let spot = spot
        (take.onset, take.end, take.page, take.moments) = (spot.span.lowerBound, spot.span.upperBound, spot.page, spot.moments)
        (take.click, take.number) = (run.click, list.next)
        going = take
        list.begin(take)
        if TakeSwitch.withSound.on, spot.page == nil, spot.moments == nil { playNotes(Double(take.onset)) }
    }

    private func stop(offered: Bool = false) {
        keep(offered: offered)
        stopNotes()
    }

    /// The take ends and is kept. Writes its sound and the piece's list of takes, with time asked of iPadOS for it.
    private func keep(offered: Bool = false) {
        let recorded = run.finish()
        defer { going = nil }
        guard recorded, piece != nil, let take = going else {
            problem = .failed
            return
        }
        if offered { made = Made(take: take, kept: false) }
        BackgroundTime.run { [self] in
            let kept = await list.finish(take)
            if kept == nil { problem = .notKept }
            if made?.take.id == take.id { made = kept.map { Made(take: $0, kept: true) } }
        }
    }

    /// The plaque's ×, or its panel opened: the take stays in the list.
    func closeMade() {
        if made != nil { made = nil }
    }

    // MARK: - Listening

    /// A take's Play: it sounds once from its start; pressed on the take that sounds, it stops.
    func play(_ take: Take) {
        if playing == take.id { return sound.stop() }
        hear([take])
    }

    /// «Новый и прежний подряд»: the newest take, then the one before it.
    func playNewAndPrevious() {
        if let both = newAndPrevious { hear(both) }
    }

    /// «Сравнить со звуком нот»: the take once, then the place's notes, or with no place chosen the notes from its start.
    func compare(_ take: Take) {
        hear([take]) { [self] in playNotes(place == nil ? Double(take.onset) : nil) }
    }

    private func hear(_ takes: [Take], then: (() -> Void)? = nil) {
        guard run.stage == .none else { return }
        problem = nil
        sound.play(takes, then: then)
    }

    /// Whatever take sounds stops, and nothing follows it.
    func stopPlaying() { sound.stop() }

    /// «Слышать щелчок» of a take recorded with the metronome: kept with the take, and heard from its next Play (a
    /// take that sounds stops). Writes the piece's list of takes.
    func hearClick(_ heard: Bool, of take: Take) {
        guard take.click != nil, take.click?.heard != heard else { return }
        if playing == take.id { sound.stop() }
        list.hearClick(heard, of: take)
    }

    // MARK: - Deleting, and what ends it

    /// «Удалить»: the take leaves the list, told with «Вернуть»; its sound goes as the piece is opened again.
    func remove(_ take: Take) {
        if playing == take.id { sound.stop() }
        if made?.take.id == take.id { closeMade() }
        list.remove(take)
        tell(take)
    }

    /// «Вернуть»: the take deleted last is in the list again.
    func putBack() { list.putBack() }

    /// The notes' sound began: a take that sounds stops, and one still counted goes, unless the notes come in with it. A take recorded goes on.
    func notesPlay() {
        if !run.entered { run.cancel() }
        sound.stop()
    }

    /// The screen goes, the app leaves it or another view covers the notes: a take being recorded is kept as it is, one
    /// still counted goes, and no take sounds on.
    func leave() {
        sound.stop()
        run.cancel()
        if recording { keep() }
    }

    func closeProblem() {
        problem = nil
    }

    /// The place changed: a take that sounds stops, a take being recorded goes on, the earlier
    /// place's; one still counted counts to the new place (`TakeRun`), or from the cursor with none.
    private func placeChanged(to place: Range<Int>?) {
        objectWillChange.send()
        self.place = place
        sound.stop()
    }
}
