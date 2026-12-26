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

    /// What sounds of the place the ramp was started on is `passage` now («+1 перед местом» on or off): the ramp goes on over
    /// it with its times round and its pace (E-ramp-4).
    func carryRamp(to passage: Range<Double>) {
        ramp?.passage = passage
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
/// it. The app says and takes a tempo in the note the meter counts (`counted`: brief 4.4.5, 4.4.8), an eighth in 3/8, a
/// dotted quarter in 6/8, a half in 2/2; the piece's own tempo is typed in that note or in quarters (`printed`).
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
    /// Whether the piece's notes were read from a PDF, so a tempo of theirs was printed there.
    var isFromPdf = false
    /// The tempo the player set for the piece in quarter notes a minute, or nil.
    var player: Int?
    /// The note the meter at the start counts, as music-core answers it.
    var counted = CountedNote.quarter
    /// The note the piece's own tempo is written and typed in: the one the meter counts, a quarter where that is shorter
    /// (3/8), as music-core keeps a tempo in whole quarters.
    var printed: CountedNote { counted.rawValue < CountedNote.quarter.rawValue ? .quarter : counted }

    /// The playback answer's "tempo", exact from its first tempo's microseconds a quarter; nil without its source or the
    /// piece's.
    static func read(_ tempo: PlaybackAnswer.StartTempo?, first: PlaybackAnswer.TempoChange?) -> TempoReading? {
        guard let tempo, let source = tempo.source, let piece = tempo.piece, let pieceSource = piece.source,
              let piecePerMinute = piece.perMinute else { return nil }
        let exact = first?.perMinute
        guard let perMinute = exact ?? tempo.perMinute else { return nil }
        return TempoReading(perMinute: perMinute, source: source, piecePerMinute: piecePerMinute, pieceSource: pieceSource, isFromPdf: piece.from == "pdf",
                            player: tempo.player, counted: tempo.countTicks.flatMap(CountedNote.init(rawValue:)) ?? .quarter)
    }

    /// Beats a minute at the start as played, in the note the meter counts. The tempo is kept in whole microseconds a
    /// quarter, so it is taken to its hundredths first: 81 quarters are 40.5 halves, not a hair less.
    var beatsPerMinute: Double { counted.perMinute(quarters: (perMinute * Self.hundredths).rounded() / Self.hundredths) }

    private static let hundredths = 100.0

    /// Whether the piece's tempo is known (version 0.5.5): only a recording's own clock, before its bars are worked out,
    /// is not; a piece without any tempo plays at its default of 80 ("default"), which is known and marked.
    var known: Bool { source != "assumed" }

    /// The tempo at the start (the piece's, or the one the player set for it) in the note the meter counts: «♪ = 144» in
    /// 3/8, «♩. = 48» in 6/8, «𝅗𝅥 = 36» in 2/2, «♩ ≈ 72» from a recording.
    var countedText: String { heardText(at: 100) }

    /// The beat heard at `percent` as a metronome mark writes it, in the note the meter counts: «♪ = 101» for 70 % of
    /// ♩ = 72 in 3/8, «♩ ≈ 39» from a recording.
    func heardText(at percent: Int) -> String {
        Self.mark(counted.sign, String(heard(at: percent)), source: source)
    }

    /// The notes' own mark in quarters, «♩ = 72», where the meter counts a shorter note (3/8); nil where
    /// `countedText` says it already, and for a tempo that is not the notes' own.
    var printedText: String? {
        guard source == "notated", printed != counted else { return nil }
        return Self.mark(printed.sign, String(Int(printed.perMinute(quarters: Double(piecePerMinute)).rounded())))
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
    func heard(at percent: Int = 100) -> Int {
        Int((beatsPerMinute * Double(percent) / 100).rounded())
    }

    /// Quarter notes a minute of `beats` of the printed note a minute, as music-core keeps them: a dotted quarter's 61 is
    /// 92 (half up), a half's 36 is 72.
    func quarterNotes(_ beats: Int) -> Int {
        Int((Double(beats) * printed.rawValue / CountedNote.quarter.rawValue).rounded())
    }

    /// The fewest and the most beats of the printed note a minute the player can set as the piece's tempo, as music-core
    /// takes it (20 to 300 quarter notes).
    var setRange: ClosedRange<Int> {
        let taken = (1...300).filter { (20...300).contains(quarterNotes($0)) }
        return (taken.first ?? 1)...(taken.last ?? 1)
    }
}
