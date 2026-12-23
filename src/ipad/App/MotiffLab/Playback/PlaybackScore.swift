import Foundation

/// music-core's playback score (`playback`): notes with the pedal already in their lengths, tempos, beats and bars.
struct PlaybackScore: Sendable {
    var notes: [PlaybackNote]
    var timeline: PlaybackTimeline
    /// Where each bar starts and the number it is printed with, in time order: "Back to playback · bar 12".
    var barNumbers: [(start: Double, number: Int)] = []
    /// Which hands the piece's notes carry, and whether any was inferred (#328).
    var hands = HandsHeld()
    /// Each beat's bar and beat, for writing a place as bar.beat (v0.5.2).
    var barBeats = BarBeats()
    /// The tempo at the start and where it comes from (v0.5.4, #511 section 17); nil from a music-core before it.
    var tempo: TempoReading?

    /// The score as music-core answers it (`PlaybackAnswer`); "hands" only `playback` writes.
    init(_ answer: PlaybackAnswer) {
        notes = answer.notes.map { PlaybackNote(onset: $0.onset, duration: $0.duration, pitch: $0.pitch, velocity: $0.velocity, track: $0.track) }
        timeline = PlaybackTimeline(
            tempos: answer.tempos.map { .init(at: $0.at, microsecondsPerQuarter: $0.microsecondsPerQuarter) },
            beats: answer.beats.map { .init(at: $0.at, downbeat: $0.downbeat) },
            bars: answer.bars.map {
                .init(start: $0.onset, beatTicks: $0.beatTicks, beatsPerBar: $0.beatsPerBar, origin: $0.origin, countTicks: $0.countTicks)
            },
            end: answer.end
        )
        barNumbers = answer.bars.map { (start: $0.onset, number: $0.number) }
        hands = HandsHeld(answer.hands)
        barBeats = BarBeats.read(answer.beats, bars: answer.bars, end: answer.end)
        tempo = TempoReading.read(answer.tempo, first: answer.tempos.first)
    }

    /// Every answer `Answer.Playback` writes, in its text (the reference's sounds); nil for a refusal or an answer that
    /// cannot be read.
    static func read(_ text: String) -> PlaybackScore? {
        FacadeAnswer.decode(PlaybackAnswer.self, text, of: "playback").map(PlaybackScore.init)
    }
}
