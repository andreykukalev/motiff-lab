import AVFoundation
import Foundation

/// The click heard again with a take that was recorded with the metronome (2.0 stage 3; brief 4.9.6; canvas B-48;
/// the stage's plan, question 2): the metronome's own click (`Metronome.clickEngine`, `ClickSound`) at the tempo and
/// the place of its bars the take began at, sounding where music-core's answer for the take's pattern says
/// (`ClickBar`, `metronome.clicks`). No click rule lives here, and nothing is read from the take's sound. It sounds
/// only while its take does: PolkaTakes starts and stops it.
@MainActor
final class TakeClicks {
    private let clock = ClickClock()
    private var engine: AVAudioEngine?

    /// Clicks the bars of `bar` at `bpm` from `seconds` into them. Starts an audio engine; silent where it cannot.
    func start(_ bar: ClickBar, bpm: Int, at seconds: Double) {
        guard let engine = try? engine ?? Metronome.clickEngine(clock) else { return }
        self.engine = engine
        clock.start(bar, bpm: Double(bpm), at: seconds)
        do {
            try engine.start()
        } catch {
            clock.stop()
        }
    }

    func stop() {
        clock.stop()
        engine?.stop()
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

    /// The pattern the take was recorded with; nil for one this app cannot read.
    var clickPattern: ClickPattern? {
        ClickPattern.kept(pattern.split(separator: ",", omittingEmptySubsequences: false))
    }

    /// How far into the metronome's bars the take began, in seconds.
    var seconds: Double { Double(offset) / Self.thousand }
}
