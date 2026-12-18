import Foundation

/// The playback tempo and what the piece's tempo is (version 0.5.4, #511 section 17), apart from `Player`: the pill
/// observes the player, whose position changes about 30 times a second while playing, so a tempo menu inside it was drawn
/// again with every report and could not be changed while playing. The tempo control observes this object alone.
@MainActor
final class TempoSetting: ObservableObject {
    /// The playback tempo, 25 % to 150 % (a step by hand is 5 %, `PolkaBehavior.speedStep`; a tempo typed or the ramp's step
    /// may leave it between); the engine changes its rate at once, the place and the loop stay.
    @Published var percent = 100 {
        didSet {
            let clamped = TempoReading.clamped(percent)
            // Out of range: setting the clamped value runs this again, which tells the engine once.
            if clamped != percent {
                percent = clamped
                return
            }
            // E-ramp-3: the pace set by any hand but the ramp's own step (the tempo's popover, the assistant's practice, a
            // resume point) ends the ramp; the hand wins and the pace is what it set.
            if !stepping, ramp != nil { ramp = nil }
            if percent != told {
                told = percent
                changed?(percent)
            }
        }
    }

    /// The percent the engine was last told, so a value clamped back to it is not sent again.
    private var told = 100

    /// The piece's tempo at the start and where it comes from, from music-core's playback score.
    @Published var reading: TempoReading?

    /// Sends the rate to the engine (set by the player).
    var changed: (@MainActor (Int) -> Void)?
    /// A step the ramp took, which the interface tells VoiceOver (E-ramp-5; set by the score's workspace).
    var stepped: (@MainActor (TempoRamp.Step) -> Void)?

    // MARK: - «Постепенно ускорять» (v1.13, TempoRamp.swift): the ramp only writes `percent`, the one pace

    /// The ramp under way over the passage Цикл loops, nil while there is none (off by default; never kept).
    @Published private(set) var ramp: TempoRamp.Run?

    /// The ramp's numbers as the player chose them last, kept on this iPad, never in the project; a change while the ramp
    /// runs applies at once to the times round already counted (E-ramp-6).
    @Published var rampNumbers: TempoRamp {
        didSet {
            rampNumbers.keep(in: defaults)
            guard var run = ramp, run.ramp != rampNumbers else { return }
            run.ramp = rampNumbers
            ramp = run
            stepPace(to: run.pace)
        }
    }

    /// While the ramp's own step writes the pace, which does not end it.
    private var stepping = false
    /// The engine's count of wraps at the last report read, nil before the first.
    private var wrapsSeen: Int?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        _rampNumbers = Published(initialValue: TempoRamp.kept(in: defaults))
    }

    /// The ramp on over `passage` (`Player.startRamp`): the pace goes to its start now and the times round are counted
    /// from here (E-ramp-1). Changes the pace.
    func startRamp(over passage: Range<Double>) {
        ramp = TempoRamp.Run(ramp: rampNumbers, passage: passage)
        stepPace(to: rampNumbers.from)
    }

    /// The ramp off; the pace stays where it came to (E-ramp-2).
    func endRamp() {
        ramp = nil
    }

    /// What the playback model now loops (`Player.apply`) or the engine is told to loop (`Player.applyLoop`): another
    /// passage, or none from the model (Цикл off, the selection changed or gone), ends the ramp (E-ramp-4).
    func endRamp(unlessLooping loop: Range<Double>?) {
        if let ramp, ramp.passage != loop { self.ramp = nil }
    }

    /// The engine's count of wraps with each position report (`Player.poll`) and the passage it loops: the times round its
    /// passage are counted, and on every `every`-th the pace steps up, held at the target. Changes the pace and hands the
    /// new one to `stepped` (E-ramp-5).
    func stepRamp(wraps: Int, looping: Range<Double>?) {
        defer { wrapsSeen = wraps }
        guard var run = ramp, let seen = wrapsSeen, wraps > seen, looping == run.passage else { return }
        run.laps += wraps - seen
        ramp = run
        let before = percent
        stepPace(to: run.pace)
        guard percent != before else { return }
        stepped?(TempoRamp.Step(pace: percent, reached: percent == run.ramp.target))
    }

    /// The pace written by the ramp's own step, which leaves the ramp on.
    private func stepPace(to pace: Int) {
        stepping = true
        percent = pace
        stepping = false
    }
}

/// music-core's `playback` "tempo" (within contract 12, v0.5.4): the tempo at the start as played and as the piece states
/// it, and the beat it is read in: a dotted quarter in 6/8 and the other compound meters, a quarter otherwise.
struct TempoReading: Equatable, Sendable {
    /// The slowest and fastest the playback goes, as a percentage of the piece's tempo (the resume points' range too).
    static let percentRange = 25...150
    /// The presets of the speed's popover, 50 % to 110 %. A step of the speed by hand, the − and + and the slider alike,
    /// is the kit's `behavior.speed-step` (5 %, PolkaBehavior.speedStep; brief 7.26: «по 1 % скорость никто не регулирует»).
    static let steps = [50, 60, 70, 80, 90, 100, 110]
    /// The speed's slider's long ticks with their numbers, every 25 % (`size.slider`: «длинные на 25/50/…/150 с подписями»).
    static let sliderMarks = 25

    static func clamped(_ percent: Int) -> Int {
        min(percentRange.upperBound, max(percentRange.lowerBound, percent))
    }

    /// Quarter notes a minute at the start as played, exact (from the first tempo's microseconds a quarter).
    var perMinute: Double
    /// "notated", "inferred", "player", "default" (nothing states one: 80, version 0.5.5) or "assumed" (a recording's clock).
    var source: String
    /// The piece's own tempo at the start, before the player's, in quarter notes rounded, and where it comes from.
    var piecePerMinute: Int
    var pieceSource: String
    /// The tempo the player set for the piece in quarter notes a minute, or nil.
    var player: Int?
    /// "quarter" or "dottedQuarter".
    var beat = "quarter"
    /// The tempo at the start as played and the piece's own, in beats a minute, as music-core rounds them.
    var playedBeats: Int?
    var pieceBeats: Int?
    /// Whether the meter at the start counts half notes (2/2, 3/2 and on): its first bar's beat, the meter's bottom
    /// note as music-core answers it, is two quarters. The tempo is still typed and read in quarters (`beat`); only
    /// «Свой темп» says it in halves too (Andrei, 2026-12-17).
    var halfBeat = false

    /// The playback answer's "tempo", exact from its first tempo's microseconds a quarter, and its first bar's beat;
    /// nil without its source or the piece's.
    static func read(_ tempo: PlaybackAnswer.StartTempo?, first: PlaybackAnswer.TempoChange?,
                     bar: PlaybackAnswer.Bar?) -> TempoReading? {
        guard let tempo, let source = tempo.source, let piece = tempo.piece, let pieceSource = piece.source,
              let piecePerMinute = piece.perMinute else { return nil }
        let exact = first?.perMinute
        guard let perMinute = exact ?? tempo.perMinute else { return nil }
        return TempoReading(perMinute: perMinute, source: source, piecePerMinute: piecePerMinute, pieceSource: pieceSource,
                            player: tempo.player, beat: tempo.beat ?? "quarter", playedBeats: tempo.beatsPerMinute,
                            pieceBeats: piece.beatsPerMinute, halfBeat: bar?.beatTicks == 2 * ticksPerQuarter)
    }

    var dotted: Bool { beat == "dottedQuarter" }

    /// The beat's note as a metronome mark writes it: "♩", or "♩." for a dotted quarter.
    var note: String { Self.note(beat: beat) }

    /// The note of `beat` ("quarter" or "dottedQuarter", as music-core names it) as a metronome mark writes it.
    static func note(beat: String) -> String { beat == "dottedQuarter" ? quarterNote + "." : quarterNote }

    /// The notes a metronome mark counts in, as its words write them.
    static let quarterNote = "♩"
    static let halfNote = "𝅗𝅥"

    /// Beats a minute at the start as played, exact: a dotted quarter lasts three halves of a quarter.
    var beatsPerMinute: Double { dotted ? perMinute * 2 / 3 : perMinute }

    /// The tempo at the start as played, in whole beats a minute.
    var startBeats: Int { playedBeats ?? Int(beatsPerMinute.rounded()) }

    /// The piece's own tempo at the start, in whole beats a minute.
    var pieceStartBeats: Int { pieceBeats ?? (dotted ? Int((Double(piecePerMinute) * 2 / 3).rounded()) : piecePerMinute) }

    /// The player's tempo for the piece in beats a minute, or nil.
    var playerBeats: Int? { player == nil ? nil : startBeats }

    /// Whether the piece's tempo is known (version 0.5.5): only a recording's own clock, before its bars are worked out,
    /// is not; a piece without any tempo plays at its default of 80 ("default"), which is known and marked.
    var known: Bool { source != "assumed" }

    /// The piece tempo (#521 section 12), the one source of truth the score's mark shows: "♩ = 92" from the notes, the
    /// player or the default, "♩ ≈ 92" from a recording, "♩ ?" for a recording's own clock. Playback pace never changes it.
    var pieceText: String { pieceText(beats: String(startBeats)) }

    /// The piece tempo as `pieceText` writes it, with `beats` for its number: «888» for the widest it can read.
    func pieceText(beats: String) -> String {
        mark(note, beats)
    }

    /// The note the meter at the start counts, as a metronome mark writes it: "𝅗𝅥" where it counts half notes (2/2,
    /// 3/2: `halfBeat`), else the beat's (`note`).
    var countedNote: String { halfBeat ? Self.halfNote : note }

    /// The tempo at the start (the piece's, or the one the player set for it) in the note the meter counts, so what it
    /// is counted in is never lost: «♩ = 72», «♩. = 48» in 6/8, «𝅗𝅥 = 36» in 2/2 (in halves as «Свой темп» says them,
    /// `halves`), «♩ ≈ 72» from a recording (Andrei, 18.12, answer 2).
    var countedText: String {
        mark(countedNote, String(halfBeat ? Self.halves(startBeats) : startBeats))
    }

    private func mark(_ sign: String, _ beats: String) -> String {
        Self.mark(sign, beats, source: source)
    }

    /// A metronome mark as the piece's tempo is written wherever words say it, the piece's top line and the library's
    /// card alike (canvas C-01, B-12: «♩ = 72», spaces round the sign): «♩ ≈ 72» from a recording, «♩ ?» for a
    /// recording's own clock.
    static func mark(_ sign: String, _ beats: String, source: String = "notes") -> String {
        switch source {
        case "assumed": return "\(sign) ?"
        case "inferred": return "\(sign) ≈ \(beats)"
        default: return "\(sign) = \(beats)"
        }
    }

    /// Beats a minute heard at `percent`, rounded: the effective speed, the piece tempo × the pace (120 at 80 % is 96).
    func heard(at percent: Int) -> Int {
        Int((beatsPerMinute * Double(percent) / 100).rounded())
    }

    /// Beats heard at `percent` in the note the meter counts (`countedNote`): halves in 2/2 and 3/2, rounded as
    /// `countedText` rounds them, else `heard(at:)` (Andrei, 18.12: the speed's heading counts as «Темп пьесы»).
    func countedHeard(at percent: Int) -> Int {
        halfBeat ? Self.halves(heard(at: percent)) : heard(at: percent)
    }

    /// The beat heard at `percent` as a metronome mark writes it, in the note the meter counts: «𝅗𝅥 = 18» in 2/2,
    /// «♩. = 40» in 6/8, «♩ = 39» in x/4, «♩ ≈ 39» from a recording.
    func countedHeardText(at percent: Int) -> String {
        mark(countedNote, String(countedHeard(at: percent)))
    }

    /// The effective speed as the pace section says it: "♩ 96", "♩ ≈ 96" from a recording, nil for a recording's own clock.
    func heardText(at percent: Int) -> String? {
        switch source {
        case "assumed": return nil
        case "inferred": return "\(note) ≈ \(heard(at: percent))"
        default: return "\(note) \(heard(at: percent))"
        }
    }

    /// The tempo the piece goes back to when the player's is cleared, in beats a minute: its own from the notes, a
    /// recording or the default; nil when the player set none.
    var ownBeats: Int? { player == nil ? nil : pieceStartBeats }

    /// Quarter notes a minute of `beats` a minute, as music-core keeps them: a dotted quarter's 61 is 92 (half up).
    func quarterNotes(_ beats: Int) -> Int {
        dotted ? (3 * beats + 1) / 2 : beats
    }

    /// Whether the player can set `beats` a minute as the piece's tempo, as music-core takes it (20 to 300 quarter notes).
    func canSet(_ beats: Int) -> Bool {
        (1...300).contains(beats) && TempoReading.canSet(quarterNotes(beats))
    }

    /// Whether music-core takes `perMinute` quarter notes as the piece's tempo (20 to 300).
    static func canSet(_ perMinute: Int) -> Bool { (20...300).contains(perMinute) }
}
