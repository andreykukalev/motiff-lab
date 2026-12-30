import Combine
import SwiftUI

/// «Записать себя» on the piece screen (2.0 stage 3; brief 4.9.6; kit rules, «Самозапись (O-03)»; canvas O-03, B-20):
/// the musician's takes of the chosen place, each recorded with the iPad's microphone after a count while «Отсчёт» is on
/// (`TakeRun`), kept on this iPad only (`TakesStore`) and heard again with the recording's own player (`RecordingPlayer`, a take played once).
/// A take belongs to the stretch it was begun at and shows there and at every place that holds that stretch whole; the
/// new one and the one before it of the place's own stretch are heard one after the other; a take can be compared with
/// the notes' sound (the take, then the place).
/// One sound at a time: a take stops the notes' sound, the notes' Play stops a take. Nothing is rated, counted or
/// compared by the app, and nothing here writes the piece's file. A take begun while the metronome clicks keeps what
/// it clicked (`TakeClick`), and with «Слышать щелчок» on, the click sounds again with the take (`TakeClicks`).
/// Not here: the views (PolkaTakesContents.swift), the microphone, the files.
@MainActor
final class PolkaTakes: ObservableObject {
    /// Why a take was not recorded, kept or heard, for the panel to word with the way on.
    enum Problem: Equatable {
        /// The microphone is not allowed: «Открыть Настройки».
        case denied
        /// The recording did not start, or nothing was recorded.
        case failed
        /// The take could not be kept on this iPad.
        case notKept
        /// A take's sound cannot be read.
        case unreadable
    }

    /// The takes of the chosen place and of the stretches inside it, the newest first.
    @Published private(set) var takes: [Take] = []
    /// The take being counted or recorded; its changes are told as this model's own.
    let run = TakeRun(recorder: WalkMicrophone.asked)
    /// The take that sounds now, by its id.
    @Published private(set) var playing: String?
    @Published private(set) var problem: Problem?
    /// Each take's wave, by its id, as it is read.
    @Published private(set) var waves: [String: RecordingWave] = [:]
    /// Stops the notes' sound, and plays the chosen place from its start: the session's.
    var stopNotes: () -> Void = {}
    var playPlace: () -> Void = {}
    /// The count to a take from a tick, at the metronome's beats a minute where it clicks; nil without one.
    var count: @MainActor (_ tick: Double, _ beatsPerMinute: Int?) -> CountInReport? = { _, _ in nil }

    private let store: TakesStore
    /// The piece's key in the store; nil for a view shown over the piece, which keeps no takes.
    private(set) var piece: String?
    /// The chosen place in whole ticks, and the place the take being recorded was begun at.
    private var place: Range<Int>?
    private var recordedPlace: Range<Int>?
    private let clicks = TakeClicks()
    private var player: RecordingPlayer?
    private var heard: AnyCancellable?
    /// The takes still to sound after the one that does, and whether the place's notes sound after them.
    private var queue: [Take] = []
    private var thenNotes = false
    private var following: Set<AnyCancellable> = []

    init(store: TakesStore = .standard) {
        self.store = store
        run.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &following)
        run.count = { [weak self] beatsPerMinute in
            guard let self, let place = self.place else { return nil }
            return self.count(Double(place.lowerBound), beatsPerMinute)
        }
        // What the count comes to is the place chosen then.
        run.$stage.sink { [weak self] stage in
            if case .recording = stage { self?.recordedPlace = self?.place }
        }.store(in: &following)
    }

    /// What follows the place. Once, from the session's `wire`.
    func wire(piece: OpenPiece, score: ScoreController) {
        self.piece = TryFirstMemory.project(of: piece)
        score.selectionModel.$selection.removeDuplicates()
            .sink { [weak self] chosen in self?.placeChanged(to: chosen.map { Self.ticks(of: $0) }) }.store(in: &following)
    }

    /// The takes of a piece that is only a PDF, of the whole of it: it has no bars to tell a place by. Kept apart from those of the
    /// notes the piece may get later (`TakesStore.pdf`). Once, from the PDF's session.
    func wire(pdf piece: OpenPiece) {
        self.piece = TryFirstMemory.project(of: piece).map(TakesStore.pdf)
        placeChanged(to: 0..<1)
    }

    /// A place's start and end in whole ticks, as a take keeps them.
    nonisolated static func ticks(of place: ScoreSelection) -> Range<Int> {
        let start = Int(place.onset.rounded())
        return start..<max(start, Int(place.end.rounded()))
    }

    // MARK: - What the panel reads

    /// When the take being recorded began; nil while none is.
    var recordingSince: Date? { run.since }
    var recording: Bool { recordingSince != nil }
    /// A count goes before the take: nothing is recorded yet.
    var counting: Bool { run.stage == .counting }

    /// The two takes «Новый и прежний подряд» plays, the newest first; nil with fewer than two of the place's stretch.
    var newAndPrevious: [Take]? {
        Self.newAndPrevious(of: takes, at: place)
    }

    /// The takes as the panel lists them: the place's own, then those of the stretches inside it.
    var groups: (own: [Take], inside: [Take]) {
        Self.groups(of: takes, at: place)
    }

    /// Whether the panel says «Место не выбрано» where its record card stands: with no place `chosen` there is nothing to
    /// record, but a take being recorded keeps its card, the time and Stop, whatever became of the place (E-takes-3); a
    /// view that keeps no takes has its own reason on the card.
    nonisolated static func saysNoPlace(chosen: ScoreSelection?, recording: Bool, keepsTakes: Bool) -> Bool {
        chosen == nil && !recording && keepsTakes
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

    /// What a take of a stretch inside the place is captioned with beside its length (O-03; kit rules 108): the own
    /// phrase or part its stretch is exactly, «Часть 2а», else its bars, «5–6» (`spoken`: in words). The stretch is the
    /// take's own, as it was played: a phrase boundary moved later changes no take. Nil while the beats are not read.
    nonisolated static func stretch(of take: Take, phrases: PiecePhrases?, beats: BarBeats, _ text: UIText) -> (shown: String, spoken: String)? {
        let span = Double(take.onset)..<Double(take.end)
        guard let address = beats.address(of: span) else { return nil }
        let own = phrases?.place(selected: span)
        let shown = PlaceName.of(own, at: address, titled: false, text).name
        return (shown, own?.kind(text) ?? address.words(text))
    }

    /// When a take was recorded, as its row names it: «Сегодня, 00:41», «Вчера, 21:15», «19 дек., 22:10».
    nonisolated static func when(_ date: Date, now: Date = Date(), calendar: Calendar = .current, _ text: UIText) -> String {
        let locale = Locale(identifier: text.language == "ru" ? "ru_RU" : "en_GB")
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate("HHmm")
        let time = formatter.string(from: date)
        if calendar.isDate(date, inSameDayAs: now) { return text.format("polkaPiece.takes.today", time) }
        if let dayBefore = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: dayBefore) {
            return text.format("polkaPiece.takes.yesterday", time)
        }
        formatter.setLocalizedDateFormatFromTemplate("dMMM")
        return text.format("polkaPiece.takes.when", formatter.string(from: date), time)
    }

    // MARK: - Recording

    /// The record button: starts a take of the chosen place, after the count while «Отсчёт» is on; pressed during the
    /// count it cancels it, then it stops and keeps the take. The first time the iPad asks for the microphone. Stops every
    /// sound of the app while it records.
    func toggleRecording() {
        switch run.stage {
        case .none: Task { await start() }
        case .preparing, .counting: run.cancel()
        case .recording: finish()
        }
    }

    private func start() async {
        guard piece != nil, place != nil else { return }
        stopPlaying()
        stopNotes()
        problem = nil
        if let refused = await run.start() { problem = refused == .denied ? .denied : .failed }
    }

    /// Stops the take and keeps it at the place it was begun at. Writes the take's file and the piece's list of takes.
    private func finish() {
        let began = recordingSince
        let recorded = run.finish()
        guard let recorded, let piece, let at = recordedPlace else {
            if began != nil { problem = .failed }
            return
        }
        let store = store
        let click = run.click
        Task {
            let kept = await Task.detached(priority: .userInitiated) {
                store.add(recorded.file, to: piece, place: at, milliseconds: recorded.milliseconds, recorded: began ?? Date(), click: click)
            }.value
            if kept == nil { problem = .notKept }
            await read()
        }
    }

    // MARK: - Listening

    /// A take's Play: it sounds once from its start; pressed on the take that sounds, it stops.
    func play(_ take: Take) {
        if playing == take.id { return stopPlaying() }
        sound([take], thenNotes: false)
    }

    /// «Новый и прежний подряд»: the newest take, then the one before it.
    func playNewAndPrevious() {
        guard let both = newAndPrevious else { return }
        sound(both, thenNotes: false)
    }

    /// «Сравнить со звуком нот»: the take once, then the place's notes.
    func compare(_ take: Take) {
        sound([take], thenNotes: true)
    }

    /// Whatever take sounds stops, and nothing follows it.
    func stopPlaying() {
        queue = []
        thenNotes = false
        silence()
        playing = nil
    }

    private func sound(_ takes: [Take], thenNotes: Bool) {
        guard run.stage == .none else { return }
        stopPlaying()
        stopNotes()
        problem = nil
        queue = takes
        self.thenNotes = thenNotes
        soundNext()
    }

    /// The next take of the queue sounds once; after the last one, the place's notes when they were asked for.
    private func soundNext() {
        silence()
        guard let piece, !queue.isEmpty else {
            playing = nil
            if thenNotes {
                thenNotes = false
                playPlace()
            }
            return
        }
        let take = queue.removeFirst()
        let player = RecordingPlayer()
        self.player = player
        playing = take.id
        let file = store.sound(of: take, in: piece)
        Task {
            await player.load(file)
            let click = await Self.clickBar(of: take)
            guard self.player === player else { return }
            guard player.ready else {
                stopPlaying()
                problem = .unreadable
                return
            }
            heard = player.$state.drop(while: { $0 != .playing }).filter { $0 == .stopped }.first()
                .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.soundNext() }
            player.playOnce(RecordingSegment(start: 0, end: player.length))
            if let click, let kept = take.click { clicks.start(click, bpm: kept.bpm, at: kept.seconds) }
        }
    }

    /// The bar of the pattern a take was recorded with, from music-core, when its click is to be heard again
    /// («Слышать щелчок»); nil for any other take.
    private static func clickBar(of take: Take) async -> ClickBar? {
        guard let kept = take.click, kept.heard, let pattern = kept.clickPattern else { return nil }
        return await PieceCore.clickBar(facadeRequest(pattern.fields(beats: kept.beats))).map { ClickBar($0) }
    }

    /// «Слышать щелчок» of a take recorded with the metronome: kept with the take, and heard from its next Play (a
    /// take that sounds stops). Writes the piece's list of takes.
    func hearClick(_ heard: Bool, of take: Take) {
        guard let piece, take.click != nil, take.click?.heard != heard else { return }
        if playing == take.id { stopPlaying() }
        let store = store
        Task {
            await Task.detached(priority: .userInitiated) { store.hearClick(heard, of: take, in: piece) }.value
            await read()
        }
    }

    private func silence() {
        clicks.stop()
        heard = nil
        player?.shutdown()
        player = nil
    }

    // MARK: - Deleting, and what ends it

    /// «Удалить»: the take's sound and its line go from this iPad. Deletes the take's file.
    func remove(_ take: Take) {
        guard let piece else { return }
        if playing == take.id { stopPlaying() }
        let store = store
        Task {
            await Task.detached(priority: .userInitiated) { store.remove(take, from: piece) }.value
            await read()
        }
    }

    /// The notes' sound began: a take that sounds stops, and one still counted goes (one sound at a time).
    func notesPlay() {
        run.cancel()
        if playing != nil { stopPlaying() }
    }

    /// The screen goes, the app leaves it or another view covers the notes: a take being recorded is kept as it is, one
    /// still counted goes, and nothing sounds on.
    func leave() {
        stopPlaying()
        run.cancel()
        if recording { finish() }
    }

    func closeProblem() {
        problem = nil
    }

    /// The place changed: its takes are read; a take that sounds stops, a take being recorded goes on, the earlier
    /// place's; one still counted counts to the new place (`TakeRun`), or goes with no place.
    private func placeChanged(to place: Range<Int>?) {
        guard place != self.place else { return }
        self.place = place
        if place == nil { run.cancel() }
        stopPlaying()
        takes = []
        Task { await read() }
    }

    /// The takes of the chosen place and of the stretches inside it, read off the main thread, and the waves of those
    /// not read yet.
    private func read() async {
        guard let piece, let place else {
            takes = []
            return
        }
        let store = store
        let found = await Task.detached(priority: .userInitiated) { store.takes(of: piece, within: place) }.value
        guard place == self.place else { return }
        takes = found
        waves = waves.filter { wave in found.contains { $0.id == wave.key } }
        for take in found where waves[take.id] == nil {
            guard let wave = await RecordingWave.read(store.sound(of: take, in: piece)) else { continue }
            waves[take.id] = wave
        }
    }
}
