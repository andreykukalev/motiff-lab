import AVFoundation

/// What the iPad does to a recording's sound on its way to the ear, but for its speed (`RecordingSpeed`): the pitch moved by
/// semitones and cents, the bass or the high notes brought out (`RecordingTone`) and the bass an octave up (`BassOctave`).
/// `RecordingPlayer.shaping`; a change is heard at once, and the recording itself never changes.
@MainActor
final class RecordingShaping: ObservableObject {
    static let semitoneRange = -12...12
    static let centRange = -50...50

    /// The shift of the pitch in semitones and, for a recording between the piano's keys, in cents (Andrei's answer 2 of
    /// 16 December); a value out of range is kept as the nearest in it, as `RecordingSpeed.percent`.
    @Published var semitones = 0 {
        didSet {
            let kept = Self.semitoneRange.nearest(to: semitones)
            if kept != semitones { semitones = kept }
            tune()
        }
    }

    @Published var cents = 0 {
        didSet {
            let kept = Self.centRange.nearest(to: cents)
            if kept != cents { cents = kept }
            tune()
        }
    }

    @Published var tone = RecordingTone.asRecorded {
        didSet { balance() }
    }

    /// What is played low sounds an octave higher; the notes stay what they are.
    @Published var bassUp = false {
        didSet { bass?.asked.on = bassUp }
    }

    /// The unit that moves the pitch, the player's.
    private weak var pitch: AVAudioUnitTimePitch?
    /// The low side and the high side, each a shelf from the middle on.
    private let sides = AVAudioUnitEQ(numberOfBands: 2)
    private var bass: BassOctaveUnit?

    /// The way of the sound in `audio` from the player's node through `pitch` and the rest to the mixer, attached and
    /// connected.
    func connect(_ node: AVAudioPlayerNode, through pitch: AVAudioUnitTimePitch, in audio: AVAudioEngine, format: AVAudioFormat) async {
        let octave = await BassOctaveUnit.node()
        bass = octave?.auAudioUnit as? BassOctaveUnit
        self.pitch = pitch
        for (band, type) in zip(sides.bands, [AVAudioUnitEQFilterType.lowShelf, .highShelf]) {
            band.filterType = type
            band.frequency = RecordingTone.middle
            band.bypass = false
        }
        var way: [AVAudioNode] = [node, sides, pitch]
        if let octave { way.append(octave) }
        way.forEach(audio.attach)
        for (from, to) in zip(way, way.dropFirst() + [audio.mainMixerNode]) {
            audio.connect(from, to: to, format: format)
        }
        tune()
        balance()
        bass?.asked.on = bassUp
    }

    private func tune() {
        pitch?.pitch = Float(semitones * 100 + cents)
    }

    private func balance() {
        for (band, gain) in zip(sides.bands, [tone.low, tone.high]) where band.gain != gain { band.gain = gain }
    }
}

extension ClosedRange where Bound == Int {
    /// The value held within the range.
    func nearest(to value: Int) -> Int {
        Swift.min(upperBound, Swift.max(lowerBound, value))
    }
}
