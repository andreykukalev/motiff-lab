import Combine
import SwiftUI

/// «Аккорды по кругу» on the piece screen (2.0 stage 3; brief 4.4.15; canvas B-49): the chords of what sounds of the
/// chosen place go round as an accompaniment, the melody silent, and the musician plays their own over them. The one
/// owner of whether the round is on, of the bars with the chord each sounds, and of which bar sounds now. music-core
/// names the chords and makes their notes (`playback.chords`, `playback` "of": "chords"; a bar with no chord is
/// silent, a chord too unsure to name stays silent and says so): this asks for them off the main thread as what
/// sounds changes, tells the player what to sound (`PlayerSound.chords`) and the page which chords to show over the
/// bars. The round stays on as the place changes and ends with the place, or where the new place has no chord to sound.
/// Not here: the views (PolkaChordsContents.swift), the sound itself (Player), the place's block on the shelf.
@MainActor
final class PolkaChordRound: ObservableObject {
    typealias Bar = ChordRoundAnswer.Bar
    /// «Играть по аккордам», and «Гармония и строение» with the sheet of a chord.
    enum Watcher { case playNow, harmony }

    /// The bars of what sounds with the chord each sounds in the round; none before they are read and with no place.
    @Published private(set) var bars: [Bar] = []
    /// Whether the round sounds in place of the piece's notes.
    @Published private(set) var on = false
    /// The index in `bars` of the bar the sound's cursor is in, while the round is on or the chords are watched; nil outside them.
    @Published private(set) var now: Int?
    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private let text: UIText
    /// The stretch the bars are of, or are being read for: what sounds of the place.
    private var stretch: Range<Double>?
    /// The key the bars are read in: the one the notes sound in (`PlayerSound.semitones`).
    private var semitones = 0
    /// Whether the chords stay off the notes: while the place's notes are hidden a chord's name would be a hint.
    private var marksHidden = false
    /// Who follows the chords with the round off too, and whether with them over the notes.
    private var watched: [Watcher: Bool] = [:]
    /// Whether a try stands in the piece somewhere in what sounds: the chords are of what is written, so there are none there.
    var tried: (Range<Double>) -> Bool = { _ in false }
    private var reading: Task<Void, Never>?
    /// Whether the round turns on once the bars are read (`begin`).
    private var begins = false
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText) {
        self.piece = piece
        self.score = score
        self.player = player
        self.text = text
    }

    /// What follows what sounds, the sound's cursor and the page. Once, from the tools' `wire`.
    func wire() {
        // Another key shown: the chords are read again in it, so their names and the notes are in one key.
        player.$sound.map(\.semitones).removeDuplicates().sink { [weak self] semitones in
            guard let self, self.semitones != semitones else { return }
            self.semitones = semitones
            self.read(self.stretch)
        }
        .store(in: &following)
        player.$selection.removeDuplicates().sink { [weak self] sounds in self?.read(sounds) }.store(in: &following)
        player.$tick.sink { [weak self] tick in self?.cursorMoved(to: tick) }.store(in: &following)
        // After a render the page keeps the marks; a page drawn anew is told them again.
        score.$shown.removeDuplicates().filter { $0 }.sink { [weak self] _ in self?.postMarks() }.store(in: &following)
    }

    // MARK: - What the screen reads

    /// Whether the round has a chord to sound: without one it is not offered (brief 7.1 rule 13).
    var offered: Bool { bars.contains { $0.state == .chord } }

    /// Whether the place's bars were read and none holds a chord to sound: the tools' row then cannot act and says
    /// so (brief 4.4.15), rather than open a panel with nothing in it. False until the bars are read.
    var noChord: Bool { Self.noChord(in: bars) }

    nonisolated static func noChord(in bars: [Bar]) -> Bool {
        !bars.isEmpty && !bars.contains { $0.state == .chord }
    }

    /// The bar that sounds after the one now: the next, and after the last the first while the place repeats.
    var next: Int? {
        now.flatMap { Self.next(after: $0, of: bars.count, looping: player.cycle) }
    }

    nonisolated static func next(after now: Int, of count: Int, looping: Bool) -> Int? {
        if now + 1 < count { return now + 1 }
        return looping && count > 1 ? 0 : nil
    }

    /// The index of the bar `tick` is in; nil outside the bars.
    nonisolated static func index(at tick: Double, in bars: [Bar]) -> Int? {
        bars.firstIndex { $0.onset <= tick && tick < $0.end }
    }

    /// The chord of bar `bar` in words while the chords stand over the notes, as VoiceOver reads it over the notes («ля минор», «аккорда
    /// нет», «аккорд без имени»); nil while they do not and for a bar outside the round.
    func spoken(bar: Int) -> String? {
        guard overNotes, let found = bars.first(where: { $0.bar == bar }) else { return nil }
        return Self.spoken(found, text)
    }

    nonisolated static func spoken(_ bar: Bar, _ text: UIText) -> String {
        switch bar.state {
        case .chord:
            let name = bar.name.isEmpty ? bar.symbol : bar.name
            return bar.own ? text.format("polkaPiece.chords.own.spoken", name) : name
        case .silent: return text["polkaPiece.chords.silent.spoken"]
        case .unnamed: return text["polkaPiece.chords.unnamed.spoken"]
        }
    }

    // MARK: - What the musician does

    /// Turns the round on or off. On, the chords sound in place of the piece's notes at once, also while playing, and
    /// stand over the bars; off, the notes sound again. Changes what the player sounds and what the page shows.
    func set(_ value: Bool) {
        begins = false
        guard value != on, !value || (offered && stretch != nil) else { return }
        on = value
        player.sound.chords = value ? stretch : nil
        followAgain()
    }

    /// Turns the round on, in a place just taken once its bars are read; the place gone meanwhile, it stays off.
    func begin() {
        if bars.isEmpty { begins = true } else { set(true) }
    }

    /// The chords of what sounds are followed by `watcher` with the round off, `marks` whether they stand over the notes; nil ends it.
    /// Changes what the page shows.
    func watch(_ watcher: Watcher, marks: Bool?) {
        guard marks != watched[watcher] else { return }
        watched[watcher] = marks
        followAgain()
    }

    /// Whether the chords are to stand over the notes, which hidden notes keep them off.
    private var overNotes: Bool { on || watched.values.contains(true) }

    /// The bar that sounds and the marks, as the round or the watch began or ended.
    private func followAgain() {
        now = on || !watched.isEmpty ? Self.index(at: player.tick, in: bars) : nil
        postMarks()
    }

    /// The place's notes were hidden or shown: hidden, the chords leave the notes (a chord's name is a hint the
    /// musician has not taken, brief 4.9.3); the round sounds on. Changes what the page shows.
    func hideMarks(_ hidden: Bool) {
        guard hidden != marksHidden else { return }
        marksHidden = hidden
        postMarks()
    }

    // MARK: - Following the place and the sound

    /// Other notes stand in the piece: the chords of what sounds are read again.
    func readAgain() { read(stretch) }

    /// What sounds changed: its bars are asked of music-core, off the main thread, and taken if it still sounds then.
    private func read(_ sounds: Range<Double>?) {
        reading?.cancel()
        stretch = sounds
        guard let sounds, !tried(sounds) else {
            take([])
            return
        }
        let core = PieceCore(piece: piece.id)
        let language = text.language
        let semitones = semitones
        reading = Task { [weak self] in
            let answer = await core.chords(sounds, semitones: semitones, language: language)
            guard let self, !Task.isCancelled, self.stretch == sounds, self.semitones == semitones else { return }
            self.take(answer.value?.bars ?? [])
        }
    }

    /// The bars of what sounds now. A round that is on goes on with them, or ends where they hold no chord to sound.
    private func take(_ read: [Bar]) {
        bars = read
        if begins { set(true) }
        guard on || !watched.isEmpty else { return }
        if on {
            on = offered && stretch != nil
            player.sound.chords = on ? stretch : nil
        }
        followAgain()
    }

    /// The sound's cursor moved: the bar that sounds now, published only as it changes (the player reports its
    /// position many times a second).
    private func cursorMoved(to tick: Double) {
        guard on || !watched.isEmpty else { return }
        let index = Self.index(at: tick, in: bars)
        guard index != now else { return }
        now = index
        postMarks()
    }

    /// The chords the page shows over the bars: each bar's that sounds, and «без имени» where the chord has none; a
    /// silent bar has no mark.
    nonisolated static func marks(_ bars: [Bar], now: Int?, unnamed: String) -> [[String: Any]] {
        bars.enumerated().compactMap { index, bar -> [String: Any]? in
            switch bar.state {
            case .chord: return ["tick": bar.onset, "text": bar.symbol, "kind": bar.own ? "own" : "chord", "now": index == now]
            case .unnamed: return ["tick": bar.onset, "text": unnamed, "kind": "unnamed", "now": false]
            case .silent: return nil
            }
        }
    }

    /// Tells the page the chords over the bars (ipad-page/page-chords.ts), none while neither the round nor a watch puts them there or the notes
    /// are hidden. The page only lays marks over the notes: nothing is engraved.
    private func postMarks() {
        guard score.shown else { return }
        let shown = overNotes && !marksHidden ? Self.marks(bars, now: now, unnamed: text["polkaPiece.chords.unnamed"]) : []
        score.scorePage.post(.chords, ["marks": shown])
    }
}
