import Combine
import SwiftUI

/// A stretch of the piece the musician worked at, as the trace says it (brief 4.3.16): where, what was done there
/// and when last. Only what was done, never how often or how well (brief 7.1 rule 19: no count, state or praise).
struct WorkTracePlace: Equatable, Identifiable, Sendable {
    let span: Range<Double>
    let firstBar: Int
    let lastBar: Int
    /// The place's notes were heard from its start to its end.
    var heardWhole = false
    /// The notes were hidden and shown again after a try («Сначала сам»).
    var tried = false
    /// A take of the place is kept on this iPad.
    var recorded = false
    /// When the musician last worked here.
    var last: Date

    var id: String { "\(span.lowerBound)-\(span.upperBound)" }
}

/// The trace's rules: which stretches were worked at, which of them a touch means, and what is said of one. Pure.
enum WorkTrace {
    /// The stretches worked at, in the piece's order: the places of the piece's path memory (its doors «listen» and
    /// «tryFirst» say what was done; a place older versions kept by another door is worked at too) and the stretches
    /// that have a take on this iPad, one entry for one stretch. `bars` gives the bars of a stretch the path does not
    /// name; a take whose bars are not known is left out.
    static func places(path: [PathAnswer.Place], takes: [Take], bars: (Range<Double>) -> ClosedRange<Int>?) -> [WorkTracePlace] {
        var found: [WorkTracePlace] = []
        for place in path {
            guard let at = VersionEntry.date(place.at) else { continue }
            found.append(WorkTracePlace(span: place.span, firstBar: place.firstBar, lastBar: place.lastBar, heardWhole: place.doors.contains("listen"),
                                        tried: place.doors.contains("tryFirst"), last: at))
        }
        for take in takes {
            let span = Double(take.onset)..<Double(take.end)
            if let index = found.firstIndex(where: { $0.span == span }) {
                found[index].recorded = true
                found[index].last = max(found[index].last, take.recorded)
            } else if let numbers = bars(span) {
                found.append(WorkTracePlace(span: span, firstBar: numbers.lowerBound, lastBar: numbers.upperBound, recorded: true, last: take.recorded))
            }
        }
        return found.sorted { ($0.span.lowerBound, $0.span.upperBound) < ($1.span.lowerBound, $1.span.upperBound) }
    }

    /// The stretch a touch at `tick` means: of those that hold it, the one worked at last; nil outside them all.
    static func place(at tick: Double, in places: [WorkTracePlace]) -> WorkTracePlace? {
        places.filter { $0.span.contains(tick) }.max { $0.last < $1.last }
    }

    /// What a stretch goes by (`PlaceName`, the one rule; brief 4.3.16, «на каких отрезках и своих фразах»): the
    /// musician's own phrase or part it is exactly by «Фраза 2», «Часть 3б» with its bars beside; any other by its bars.
    static func name(_ place: WorkTracePlace, phrases: PiecePhrases?, pickupBeat: Int?, _ text: UIText) -> PlaceName {
        PlaceName.of(phrases?.place(selected: place.span), bars: place.firstBar...max(place.lastBar, place.firstBar),
                     pickupBeat: pickupBeat, titled: false, text)
    }

    /// The same for VoiceOver, its bars in words: «Фраза 2, такты 5–8»; any other stretch «такты 17–22».
    static func spokenName(_ place: WorkTracePlace, phrases: PiecePhrases?, _ text: UIText) -> String {
        let bars = barsText(place.firstBar, place.lastBar, text)
        return (phrases?.place(selected: place.span)).map { $0.kind(text) + ", " + bars } ?? bars
    }

    /// What was done at a stretch, a line each, the last saying when: «прослушали целиком», «пробовали сами»,
    /// «записывали себя», «последний раз вчера».
    static func lines(_ place: WorkTracePlace, now: Date = Date(), calendar: Calendar = .current, _ text: UIText) -> [String] {
        var lines: [String] = []
        if place.heardWhole { lines.append(text["polkaPiece.trace.heard"]) }
        if place.tried { lines.append(text["polkaPiece.trace.tried"]) }
        if place.recorded { lines.append(text["polkaPiece.trace.recorded"]) }
        lines.append(lastWords(place.last, now: now, calendar: calendar, text))
        return lines
    }

    /// «последний раз сегодня», «последний раз вчера», «последний раз 19 дек.».
    static func lastWords(_ last: Date, now: Date, calendar: Calendar, _ text: UIText) -> String {
        if calendar.isDate(last, inSameDayAs: now) { return text["polkaPiece.trace.last.today"] }
        if let dayBefore = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(last, inSameDayAs: dayBefore) {
            return text["polkaPiece.trace.last.yesterday"]
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: text.language == "ru" ? "ru_RU" : "en_GB")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate(calendar.isDate(last, equalTo: now, toGranularity: .year) ? "dMMM" : "dMMMyyyy")
        return text.format("polkaPiece.trace.last.on", formatter.string(from: last))
    }
}

/// The trace of the musician's work on the piece screen (2.0 stage 3; brief 4.3.16, 4.3.17, 7.34; canvas B-106): where
/// the musician worked and what was done there, from what is already kept, the piece's path memory (ADR 0040) and
/// the takes on this iPad (TakesStore); nothing new is kept for it, and nothing is counted. It is no standing layer of
/// the sheet: the musician asks for it in «Ещё», the page then draws a dotted line under each stretch, a touch of one
/// opens its card («Здесь вы работали») with «Выбрать это место», and the trace goes as a place is chosen from it or
/// it is put away. The one owner of the stretches read, of whether the trace shows and of the card open. It also keeps
/// the path memory's step «listen» as a place's own notes sound whole (HeardWhole), once a place each visit. The app
/// advises no next step from any of it (brief 4.3.17).
/// Not here: the views (PolkaWorkTraceViews.swift), the lines under the notes (ipad-page/page-trace.ts).
@MainActor
final class PolkaWorkTrace: ObservableObject {
    /// The stretches worked at, in the piece's order; none before they are read.
    @Published private(set) var places: [WorkTracePlace] = []
    /// Whether the trace shows in the notes.
    @Published private(set) var shown = false
    /// The stretch whose card is open; nil for none.
    @Published private(set) var opened: WorkTracePlace?
    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private let text: UIText
    private let store: TakesStore
    private var hearing = HeardWhole()
    /// The places whose step «listen» was kept this visit.
    private var kept: Set<Range<Double>> = []
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText, store: TakesStore = .standard) {
        self.piece = piece
        self.score = score
        self.player = player
        self.text = text
        self.store = store
    }

    /// What follows the sound and the page, and the first read. Once, from the tools' `wire`.
    func wire() {
        player.$tick.sink { [weak self] tick in self?.soundMoved(to: tick) }.store(in: &following)
        // After a render the page keeps the lines; a page drawn anew is told them again.
        score.$shown.removeDuplicates().filter { $0 }.sink { [weak self] _ in self?.postLines() }.store(in: &following)
        Task { await read() }
    }

    /// Reads the stretches worked at: the path memory from music-core and the takes from this iPad's store, both off
    /// the main thread. Changes what the trace holds and, while it shows, the lines under the notes.
    func read() async {
        let core = PieceCore(piece: piece.id)
        let key = TryFirstMemory.project(of: piece)
        let store = store
        let path = await core.path(language: text.language).value?.places ?? []
        let takes = await Task.detached(priority: .userInitiated) { key.map { store.takes(of: $0) } ?? [] }.value
        let beats = player.barBeats
        let read = WorkTrace.places(path: path, takes: takes) { span in
            guard let first = beats.at(span.lowerBound)?.bar, let last = beats.at(span.upperBound - 1)?.bar, first <= last else { return nil }
            return first...last
        }
        guard read != places else { return }
        places = read
        if let open = opened { opened = read.first { $0.span == open.span } }
        postLines()
    }

    // MARK: - What the musician does

    /// «Где вы работали» in «Ещё»: the trace shows in the notes, read anew, or is put away with its card. Changes what
    /// the page draws.
    func show(_ wanted: Bool) {
        guard wanted != shown else { return }
        shown = wanted
        opened = nil
        postLines()
        if wanted { Task { await read() } }
    }

    /// A touch of the notes at `tick` while the trace shows: the card of the stretch there opens, and a touch outside
    /// every stretch closes the card.
    func touched(at tick: Double) {
        guard shown else { return }
        opened = WorkTrace.place(at: tick, in: places)
    }

    /// The card closed by its cross.
    func closeCard() {
        opened = nil
    }

    /// «Выбрать это место»: the stretch becomes the place, in place of the one there was, and the trace is put away.
    /// Changes the place and what the page draws.
    func choose(_ place: WorkTracePlace) {
        show(false)
        Task { await score.select(place.span.lowerBound, place.span.upperBound, replaces: true) }
    }

    /// The stretch bar `tick` starts in belongs to while the trace shows, for VoiceOver's bar; nil outside the trace.
    func place(at tick: Double) -> WorkTracePlace? {
        shown ? WorkTrace.place(at: tick, in: places) : nil
    }

    // MARK: - The sound and the page

    /// The player's report: as the place's own notes come to its end from its start, the path memory keeps «listen»
    /// there, once a place each visit; not for a view only shown over the piece, nor while anything but the piece
    /// whole sounds (`listens`). Changes the piece's path memory.
    private func soundMoved(to tick: Double) {
        let place = score.selectionModel.selection.map { $0.onset..<$0.end }
        let own = Self.listens(playing: player.state == .playing, sound: player.sound, alone: player.hearingAlone)
        guard hearing.heard(tick, playing: own, place: place), let place, !piece.shownOnly, kept.insert(place).inserted else { return }
        let core = PieceCore(piece: piece.id)
        let now = ISO8601DateFormatter().string(from: Date())
        let language = text.language
        Task { [weak self] in
            _ = await core.keepPathStep(place, door: "listen", now: now, language: language)
            await self?.read()
        }
    }

    /// Whether what sounds is the musician listening to the piece: it plays, whole (`PlayerSound.whole`: never one
    /// hand alone, the rhythm without pitch, the chords' round or the guitar's version), and not notes heard on their
    /// own in the place's stead (a rhythm finding's bars, a scale: `Player.hearingAlone`).
    nonisolated static func listens(playing: Bool, sound: PlayerSound, alone: Bool) -> Bool {
        playing && !alone && sound.whole
    }

    /// Tells the page the stretches to draw a line under (ipad-page/page-trace.ts), none while the trace is put away.
    /// The page only lays lines over the notes: nothing is engraved.
    private func postLines() {
        guard score.shown else { return }
        let lines = shown ? places.map { ["start": $0.span.lowerBound, "end": $0.span.upperBound] } : []
        score.scorePage.post(.trace, ["places": lines])
    }
}
