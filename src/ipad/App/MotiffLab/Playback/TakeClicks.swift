import AVFoundation
import Foundation

/// The clicks of a take: the count before one recorded without the metronome (brief 4.4.16), and the click heard again
/// with a take that was recorded with it (2.0 stage 3; brief 4.9.6; canvas B-48; the stage's plan, question 2): the
/// metronome's own click (`ClickClock`, `ClickSound`) at the tempo and the place of its bars the take began at, sounding
/// where music-core's answer for the take's pattern says (`ClickBar`, `metronome.clicks`). No click rule lives here, and
/// nothing is read from the take's sound. TakeRun and PolkaTakes start and stop it.
@MainActor
final class TakeClicks {
    let clock = ClickClock()
    private var engine: AVAudioEngine?
    /// Starts the clicks' engine again after a route change while they sound, and stops them when a call takes the audio,
    /// the app goes to the background or the headphones go.
    private var keeper: EngineKeeper?

    /// Clicks the bars of `bar` at `bpm` from `seconds` into them. Starts an audio engine; silent where it cannot.
    func start(_ bar: ClickBar, bpm: Int, at seconds: Double) {
        sound { clock.start(bar, bpm: Double(bpm), at: seconds) }
    }

    /// Clicks a count and then is silent. Starts an audio engine; the clock does not count where it cannot.
    func start(_ count: CountInReport) {
        sound { clock.start(count, then: nil) }
    }

    func stop() {
        clock.stop()
        engine?.stop()
    }

    private func sound(_ begin: () -> Void) {
        guard let engine = try? engine ?? clock.makeEngine() else { return }
        if self.engine == nil { keeper = EngineKeeper(engine, wanted: { [clock] in clock.goes }) { [weak self] in self?.stop() } }
        self.engine = engine
        begin()
        do {
            try engine.start()
        } catch {
            clock.stop()
        }
    }
}

extension TakeClick {
    /// The milliseconds of a second.
    private static let thousand = 1000.0

    /// What the metronome clicks now (`Metronome.clicking`), as a take that begins now keeps it; the click is not
    /// heard again until the musician asks.
    init(_ clicking: (bpm: Int, beats: Int, pattern: ClickPattern, seconds: Double)) {
        self.init(bpm: clicking.bpm, beats: clicking.beats, pattern: clicking.pattern.kept,
                  offset: Int((clicking.seconds * Self.thousand).rounded()))
    }

    /// What the metronome clicks for a take that begins `early` seconds before the end of the count `report`, with which
    /// its bars begin: a take that begins before them keeps the end of the pattern's turn before.
    init(_ clicking: (bpm: Int, beats: Int, pattern: ClickPattern, seconds: Double), after report: CountInReport, early: Double) {
        let bars = clicking.pattern.silence ? clicking.pattern.clickBars + clicking.pattern.silentBars : 1
        let turn = Double(bars * clicking.beats) * 60 / Double(clicking.bpm)
        let begins = report.count.into / report.ticksPerSecond - early
        self.init((clicking.bpm, clicking.beats, clicking.pattern, begins < 0 ? begins + turn * (-begins / turn).rounded(.up) : begins))
    }

    /// The pattern the take was recorded with; nil for one this app cannot read.
    var clickPattern: ClickPattern? {
        ClickPattern.kept(pattern.split(separator: ",", omittingEmptySubsequences: false))
    }

    /// How far into the metronome's bars the take began, in seconds.
    var seconds: Double { Double(offset) / Self.thousand }
}
