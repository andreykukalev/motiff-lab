import Combine
import SwiftUI

/// What «Сыграть сразу» does with the piece's sound, which is the session's.
@MainActor
protocol PolkaPlayNowHost: AnyObject {
    /// Why nothing can sound yet.
    var soundWaits: String? { get }
    func stopSound()
    func playPlaceFromStart(from tick: Double?)
}

/// «Сыграть сразу» of the whole piece and «Играть по аккордам» at the notes (brief 4.7.6, 4.7.9; canvas VP-14, B-113, B-112): the bass, the chords
/// and the beginning of the melody of a place, each played round. The one owner of the place they are of, of what of them sounds
/// (`part`) and of how: the bass's kind, the melody by the app (`together`) and the chords over the notes. The place is the musician's
/// chosen one, else the line with the cursor (PolkaToolsLine), else their own section there, which music-core gives (`playback.now`) and
/// which is taken in the line's place. music-core writes the notes; the player sounds them (`PlayerSound.now`). What the musician chose
/// is kept while the piece is open.
@MainActor
final class PolkaPlayNow: ObservableObject {
    /// The panel open: the cards of «Сыграть сразу», whose Play stops its part, or «Играть по аккордам», where the part stays through a pause.
    enum Screen { case cards, chords }
    enum Part: String { case bass, chords, melody }

    /// The place read, and what it offers.
    struct Place: Equatable {
        let chosen: ScoreSelection
        /// The musician chose it, not the app.
        let theirs: Bool
        let offers: PlayNowAnswer

        var ticks: Range<Double> { chosen.onset..<chosen.end }
    }

    @Published private(set) var screen: Screen?
    /// nil before it is read and with nothing to take.
    @Published private(set) var place: Place?
    /// What sounds, or stands paused in «Играть по аккордам».
    @Published private(set) var part: Part?
    @Published private(set) var bass = PlayNowAnswer.Bass.Kind.one
    /// The app plays the melody while the musician plays the bass or the chords; off, it plays those.
    @Published private(set) var together = true
    @Published private(set) var overNotes = true
    private let core: PieceCore
    private let score: ScoreController
    private let player: Player
    private let line: PolkaToolsLine
    private let language: String
    private weak var host: PolkaPlayNowHost?
    private var reading: Reading?
    private var asked: Task<Void, Never>?
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, line: PolkaToolsLine, language: String) {
        core = PieceCore(piece: piece.id)
        self.score = score
        self.player = player
        self.line = line
        self.language = language
    }

    /// Follows the place, the key shown and the sound; the chords' round, the rhythm alone and a hand chosen, which the musician then
    /// wants to hear, end a part, and a part ends the first two. Once, from the session's `wire`.
    func wire(host: PolkaPlayNowHost, chords: PolkaChordRound, rhythm: PolkaRhythmModel) {
        self.host = host
        // On the next turn: whose the place is and the key are set by then.
        score.selectionModel.$selection.removeDuplicates().map { _ in () }
            .merge(with: score.selectionModel.$chosenPlace.map { _ in () })
            .merge(with: player.$sound.map(\.semitones).removeDuplicates().map { _ in () }).receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.read() }.store(in: &following)
        player.$state.removeDuplicates().filter { $0 == .stopped }
            .sink { [weak self] _ in if self?.screen != .chords { self?.end() } }.store(in: &following)
        // On the next turn too: the rhythm and the hand are the player's `sound` as well, which is being set.
        chords.$on.merge(with: rhythm.$alone).filter { $0 }.map { _ in () }
            .merge(with: player.$sound.map(\.hands).removeDuplicates().dropFirst().map { _ in () }).receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.end() }.store(in: &following)
        $part.filter { $0 != nil }.sink { [weak chords, weak rhythm] _ in
            chords?.set(false)
            rhythm?.soundAlone(false)
        }.store(in: &following)
        $screen.combineLatest($overNotes).map { $0 == .chords ? $1 : nil }.removeDuplicates()
            .sink { [weak chords] marks in chords?.watch(marks: marks) }.store(in: &following)
    }

    // MARK: - What the panels read

    /// Whether the piece's hands can be told apart: only then can the app play the melody alone.
    var apart: Bool { player.handsHeld.canSeparate }

    // MARK: - What the musician does

    /// The panel opened, went to the other or closed (nil), which stops what sounds.
    func show(_ screen: Screen?) {
        guard screen != self.screen else { return }
        self.screen = screen
        if screen == nil {
            asked?.cancel()
            reading = nil
            stop()
        } else {
            read()
        }
    }

    /// The Play of a card: its part goes round from the start of the place, chosen for it, or stops. The place there was can be brought back.
    func press(_ part: Part) {
        if self.part == part { return stop() }
        ask { await $0.start(part) }
    }

    func choose(_ kind: PlayNowAnswer.Bass.Kind) {
        bass = kind
        sound()
    }

    func play(together: Bool) {
        self.together = together
        // A hand chosen on the shelf or the chords' round had ended it: the harmony is asked for again.
        if screen == .chords, part == nil { part = .chords }
        sound()
    }

    func show(overNotes: Bool) { self.overNotes = overNotes }

    /// A bar of the whole piece touched: what sounds stops, the cursor goes there and its line, or their section there, is taken.
    func touched(_ tick: Double) {
        ask { now in
            await now.silence()
            guard !Task.isCancelled else { return }
            now.player.apply(.place(tick))
            // The line and the section are looked for at the player's own cursor, which the engine moves; one that stands (no sound) is not waited for.
            for await at in now.player.$tick.timeout(.seconds(1), scheduler: DispatchQueue.main).values where abs(at - tick) < 1 { break }
            guard !Task.isCancelled else { return }
            if let chosen = now.score.selectionModel.chosen, !(chosen.onset..<chosen.end).contains(tick) { now.score.clearSelection() }
            _ = await now.line.take()
        }
    }

    // MARK: - The place

    /// What `place` was read for, and their section last taken in a line's place.
    private struct Reading: Equatable {
        var screen: Screen?
        var semitones: Int
        var section: Range<Double>?
    }

    /// Reads what the place offers; none is read with the panels closed. A part's own place (the melody's beginning) changes nothing.
    private func read() {
        guard let screen else { return }
        guard let chosen = score.selectionModel.selection else { return leave() }
        let took = score.selectionModel.took(chosen)
        let ticks = chosen.onset..<chosen.end
        let asks = Reading(screen: screen, semitones: player.sound.semitones, section: reading?.section)
        if reading == asks, let place, ticks == place.ticks || took && ticks == place.offers.melody.ticks {
            // The same stretch, now chosen by the musician.
            if !took, !place.theirs { self.place = Place(chosen: chosen, theirs: true, offers: place.offers) }
            return
        }
        reading = asks
        let (core, cursor, language) = (core, took ? player.tick : nil, language)
        Task { [weak self] in
            let answer = await core.playNow(ticks, cursor: cursor, semitones: asks.semitones, language: language).value
            guard let self, reading == asks else { return }
            guard score.selectionModel.selection == chosen, score.selectionModel.took(chosen) == took else {
                // The same stretch, now of other notes or the musician's own, is told by no other read.
                if score.selectionModel.selection.map({ $0.onset..<$0.end }) == ticks { readAnew() }
                return
            }
            guard let answer else { return leave() }
            let section = took && answer.place.section ? answer.place.ticks : nil
            reading?.section = section
            // Their section in the line's place, which is read in its turn.
            if let section, section != ticks, section != asks.section { return await take(section) }
            place = Place(chosen: chosen, theirs: isTheirs(ticks, took: took), offers: answer)
            if part == .melody || screen == .cards && answer.basses.isEmpty { end() } else { sound() }
        }
    }

    /// What the place offers read again, as a try was put into the piece or taken out: the place itself and a melody that sounds stay.
    func readAgain() {
        guard let place else { return readAnew() }
        let (core, language, semitones) = (core, language, player.sound.semitones)
        Task { [weak self] in
            let cursor = place.offers.place.section ? place.ticks.lowerBound : nil
            let answer = await core.playNow(place.ticks, cursor: cursor, semitones: semitones, language: language).value
            guard let self, let answer, screen != nil, let now = self.place, now.ticks == place.ticks, player.sound.semitones == semitones else { return }
            self.place = Place(chosen: now.chosen, theirs: now.theirs, offers: answer)
            if screen == .cards, part != .melody, answer.basses.isEmpty { stop() } else { sound() }
        }
    }

    private func readAnew() {
        reading = nil
        read()
    }

    private func isTheirs(_ ticks: Range<Double>, took: Bool) -> Bool { !took || place?.theirs == true && place?.ticks == ticks }

    private func leave() {
        place = nil
        reading = nil
        // «Играть по аккордам» goes on at the next place.
        if screen == .chords { player.sound.now = nil } else { end() }
    }

    /// A stretch chosen for a part or in the line's place: a step the musician can take back only where it was their place.
    private func take(_ ticks: Range<Double>) async {
        guard score.selectionModel.selection.map({ $0.onset..<$0.end }) != ticks else { return }
        let theirs = score.selectionModel.chosen != nil
        await score.select(request: ScoreController.spanRequest(ticks.lowerBound, ticks.upperBound), step: theirs, replaces: theirs, byTool: true)
    }

    // MARK: - The sound

    /// One thing asked at a time: the next takes its place.
    private func ask(_ act: @escaping @MainActor (PolkaPlayNow) async -> Void) {
        let before = asked
        before?.cancel()
        asked = Task { [weak self] in
            await before?.value
            guard let self, !Task.isCancelled else { return }
            await act(self)
        }
    }

    private func start(_ part: Part) async {
        await silence()
        guard !Task.isCancelled, let host, host.soundWaits == nil, let place else { return }
        await take(part == .melody ? place.offers.melody.ticks : place.ticks)
        guard !Task.isCancelled, screen != nil else { return }
        self.part = part
        sound()
        // The engine has the part's notes before it starts, so the piece's own are not heard first.
        await player.soundApplied?.value
        // Something else, a draft opened from its plate, may cover the notes by now.
        guard !Task.isCancelled, screen != nil, self.part == part, !score.covered else { return end() }
        if !player.cycle { player.apply(.cycle) }
        host.playPlaceFromStart(from: nil)
    }

    /// What sounds stops, and the player has said so.
    private func silence() async {
        guard player.state != .stopped else { return }
        host?.stopSound()
        for await state in player.$state.values where state == .stopped { return }
    }

    /// The part ends as the player says it has stopped, so the notes are not heard in between.
    private func stop() {
        guard part != nil else { return }
        if player.state == .stopped { end() } else { host?.stopSound() }
    }

    /// The piece's own notes sound again.
    private func end() {
        guard part != nil else { return }
        part = nil
        player.sound.now = nil
    }

    /// The player is told what of the place sounds, also while it plays: the piece's own notes where its chords are not read surely.
    private func sound() {
        guard let part, let place else { return }
        var now = Self.sound(of: part, bass: bass, together: together, apart: apart, over: place.ticks)
        if place.offers.basses.isEmpty, now != .melody { now = nil }
        if player.sound.now != now { player.sound.now = now }
    }

    /// What sounds for a `part` of the stretch: the melody alone where the app is to play it and the hands can be told `apart`, the piece's own notes (nil) for
    /// the melody where they cannot.
    nonisolated static func sound(of part: Part, bass: PlayNowAnswer.Bass.Kind, together: Bool, apart: Bool, over stretch: Range<Double>) -> PlayNowSound? {
        if part == .melody || together, apart { return .melody }
        switch part {
        case .bass: return .bass(bass, stretch)
        case .chords: return .chords(stretch)
        case .melody: return nil
        }
    }
}

/// The panels of «Сыграть сразу» as the screen's open panel goes and comes, and those of the whole piece closed with it.
struct PolkaPlayNowFollows: ViewModifier {
    let session: PolkaPieceSession
    /// The whole piece shows.
    let whole: Bool
    @Binding var open: PolkaOpenPanel

    func body(content: Content) -> some View {
        content
            .onChange(of: whole) { _, whole in if !whole, open.kept?.isOfWhole == true { open.shown = nil } }
            .onChange(of: open.kept?.playNow) { _, screen in session.offers.playNow.show(screen) }
    }
}
