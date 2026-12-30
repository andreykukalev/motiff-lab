import Foundation

/// The playback tempo and what the piece's tempo is (version 0.5.4, #511 section 17), apart from `Player`: the pill
/// observes the player, whose position changes about 30 times a second while playing, so a tempo menu inside it was drawn
/// again with every report and could not be changed while playing. The tempo control observes this object alone.
@MainActor
final class TempoSetting: ObservableObject {
    /// The tempo played as a share of the piece's, exact, 0.1 to 1.25 (`TempoShare`); the engine changes its rate at once, the
    /// place and the loop stay.
    @Published var share = TempoShare.whole {
        didSet {
            let clamped = TempoShare.clamped(share)
            // Out of range: setting the clamped value runs this again, which tells the engine once.
            if clamped != share {
                share = clamped
                return
            }
            // E-ramp-3: the pace set by any hand but the ramp's own step (the tempo's popover, the assistant's practice, a
            // resume point) ends the ramp; the hand wins and the pace is what it set.
            if !stepping, ramp != nil { ramp = nil }
            if share != told {
                told = share
                changed?(share)
            }
        }
    }

    /// The share the engine was last told, so a value clamped back to it is not sent again.
    private var told = TempoShare.whole

    /// The piece's tempo at the start and where it comes from, from music-core's playback score.
    @Published var reading: TempoReading?

    /// Sends the rate to the engine (set by the player).
    var changed: (@MainActor (Double) -> Void)?
    /// A step the ramp took, which the interface tells VoiceOver (E-ramp-5; set by the score's workspace).
    var stepped: (@MainActor (TempoRamp.Step) -> Void)?

    // MARK: - «Ускорять по кругу» (TempoRamp.swift): the ramp only writes `share`, the one pace

    /// The ramp under way over the passage Цикл loops, nil while there is none (off by default; never kept).
    @Published private(set) var ramp: TempoRamp.Run?

    /// The ramp's numbers as the player chose them last, kept on this iPad, never in the project; a change while the ramp
    /// runs applies at once to the times round already counted; the target raised, to those that climbed to it alone (E-ramp-6).
    @Published var rampNumbers: TempoRamp {
        didSet {
            rampNumbers.keep(in: defaults)
            guard var run = ramp, run.ramp != rampNumbers else { return }
            if rampNumbers.target > run.ramp.target { run.laps = run.ramp.climbed(run.laps) }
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

    /// The ramp ended by the assistant's action going on from the round it had come to («Вернуть как было»), by the numbers as
    /// they are now. Changes the pace.
    func resumeRamp(_ run: TempoRamp.Run) {
        var run = run
        run.ramp = rampNumbers
        ramp = run
        stepPace(to: run.pace)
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
        let before = share
        stepPace(to: run.pace)
        guard share != before else { return }
        stepped?(TempoRamp.Step(pace: share, reached: run.next == nil))
    }

    /// The pace written by the ramp's own step, which leaves the ramp on.
    private func stepPace(to pace: Double) {
        stepping = true
        share = pace
        stepping = false
    }
}

/// What a hand may set the tempo to. While the beats are known it is always a whole number of them, or a limit; a tempo not
/// known goes by shares.
extension TempoSetting {
    private var known: TempoReading? { reading.flatMap { $0.known ? $0 : nil } }

    /// A step of − or + on the shelf: from the number shown to the metronome's next mark, or to the limit before it.
    func stepped(up: Bool) -> Double { stepped(from: share, up: up) }

    /// The number shown a beat a minute slower or faster, the window's −1 and +1.
    func moved(up: Bool) -> Double {
        guard let known else { return TempoShare.stepped(share, by: Self.unknownFineStep, up: up) }
        return known.share(of: known.heard(at: share) + (up ? 1 : -1) * PolkaBehavior.tempoFineStep)
    }

    /// What `share`, where a finger is along a slider, sets: the nearest tempo, a limit exactly at its end.
    func rounded(_ share: Double) -> Double {
        let share = TempoShare.clamped(share)
        if share == TempoShare.range.lowerBound || share == TempoShare.range.upperBound { return share }
        return known.map { $0.share(of: $0.heard(at: share)) } ?? TempoShare.rounded(share)
    }

    /// The same step from another tempo, an end of the ramp.
    func stepped(from share: Double, up: Bool) -> Double {
        guard let known else { return TempoShare.stepped(share, by: Self.unknownStep, up: up) }
        return known.share(of: MetronomeMarks.next(from: known.heard(at: share), up: up))
    }

    private static let unknownStep = 0.05
    private static let unknownFineStep = 0.01
}

/// music-core's `playback` "tempo" (within contract 12, v0.5.4): the tempo at the start as played and as the piece states
/// it. The app says and takes a tempo in the note the meter counts (`counted`: brief 4.4.5, 4.4.8), an eighth in 3/8, a
/// dotted quarter in 6/8, a half in 2/2, as a whole number of beats a minute with its share of the piece's.
struct TempoReading: Equatable, Sendable {
    /// Quarter notes a minute at the start as played, exact (from the first tempo's microseconds a quarter).
    var perMinute: Double
    /// "notated", "inferred", "player", "default" (nothing states one: 80, version 0.5.5) or "assumed" (a recording's clock).
    var source: String
    /// The piece's own tempo at the start, before the player's, in quarter notes, exact, and where it comes from.
    var piecePerMinute: Double
    var pieceSource: String
    /// Whether the piece's notes were read from a PDF, so a tempo of theirs was printed there.
    var isFromPdf = false
    /// The tempo the player set for the piece in quarter notes a minute, or nil.
    var player: Int?
    /// The note the meter at the start counts, as music-core answers it.
    var counted = CountedNote.quarter

    /// The playback answer's "tempo", exact from its first tempo's microseconds a quarter; nil without its source or the
    /// piece's.
    static func read(_ tempo: PlaybackAnswer.StartTempo?, first: PlaybackAnswer.TempoChange?) -> TempoReading? {
        guard let tempo, let source = tempo.source, let piece = tempo.piece, let pieceSource = piece.source,
              let piecePerMinute = piece.exact, let perMinute = first?.perMinute ?? tempo.perMinute else { return nil }
        return TempoReading(perMinute: perMinute, source: source, piecePerMinute: toHundredths(piecePerMinute), pieceSource: pieceSource, isFromPdf: piece.from == "pdf",
                            player: tempo.player, counted: tempo.countTicks.flatMap(CountedNote.init(rawValue:)) ?? .quarter)
    }

    /// The piece's tempo in quarters a minute: the player's, a whole number, else its own.
    var quarters: Double { player.map(Double.init) ?? piecePerMinute }

    /// Beats a minute at the start as played, in the note the meter counts.
    var beatsPerMinute: Double { exactBeats(quarters: perMinute) }

    private func exactBeats(quarters: Double) -> Double { counted.perMinute(quarters: Self.toHundredths(quarters)) }

    /// The tempo is kept in whole microseconds a quarter, so it is taken to its hundredths: 81 quarters are 40.5 halves, not a hair
    /// less.
    private static func toHundredths(_ quarters: Double) -> Double { (quarters * hundredths).rounded() / hundredths }

    private static let hundredths = 100.0

    /// Whether the piece's tempo is known (version 0.5.5): only a recording's own clock, before its bars are worked out,
    /// is not; a piece without any tempo plays at its default of 80 ("default"), which is known and marked.
    var known: Bool { source != "assumed" }

    /// The tempo at the start (the piece's, or the one the player set for it) in the note the meter counts: «♪ = 144» in
    /// 3/8, «♩. = 48» in 6/8, «𝅗𝅥 = 36» in 2/2, «♩ ≈ 72» from a recording.
    var countedText: String { heardText(at: TempoShare.whole) }

    /// The beat heard at `share` as a metronome mark writes it, in the note the meter counts: «♪ = 101» for 0.7 of
    /// ♩ = 72 in 3/8, «♩ ≈ 39» from a recording.
    func heardText(at share: Double) -> String {
        Self.mark(counted.sign, String(heard(at: share)), source: source)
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

    /// Beats a minute heard at `share`, rounded: 144 at 0.7 is 101.
    func heard(at share: Double = TempoShare.whole) -> Int {
        Int((beatsPerMinute * share).rounded())
    }

    /// The share `beats` a minute are, within the tempo's limits; the piece's own number is 1.0 exactly, though the piece may
    /// go at a part of a beat more or less (40.5 halves are said as 41).
    func share(of beats: Int) -> Double {
        beats == heard() ? TempoShare.whole : TempoShare.clamped(Double(beats) / beatsPerMinute)
    }

    // MARK: - The piece's own tempo corrected

    /// The quarters a minute music-core takes as a piece's tempo, whole ones only.
    static let setQuarters = 20...300

    /// The whole quarters a minute that move the piece's own number of beats a step up or down from `quarters`: a beat, or in a
    /// meter that counts less than a quarter (3/8) the two eighths a whole quarter is, from ♪ = 145 the one to the next. nil past
    /// what music-core takes.
    func pieceStep(from quarters: Double, up: Bool) -> Int? {
        let whole = Self.setQuarters
        let ahead = up ? Array(whole) : whole.reversed()
        return ahead.first { next in
            let next = Double(next)
            return (up ? next > quarters : next < quarters) && beats(quarters: next) != beats(quarters: quarters)
        }
    }

    /// Beats a minute of the counted note for `quarters` a minute, as `heard` says them.
    func beats(quarters: Double) -> Int { Int(exactBeats(quarters: quarters).rounded()) }
}
