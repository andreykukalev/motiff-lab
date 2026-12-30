import AVFoundation

/// The sound of one window of a recording as an engine hears it: mono, at the engine's own rate, with silence where the
/// window lies outside the recording.
enum WindowSound {
    struct Unreadable: Error {}

    /// The samples of the window, in milliseconds of the recording at `url`; throws when the iPad cannot read it.
    static func read(_ window: Range<Int>, of url: URL, rate: Int) throws -> [Float] {
        let before = max(0, -window.lowerBound) * rate / 1000
        var sound = [Float](repeating: 0, count: window.count * rate / 1000)
        var filled = before
        let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(rate), channels: 1, interleaved: false)
        let start = Double(max(0, window.lowerBound)) / 1000
        let read = RecordingSound.decode(url, to: format, from: start, wanted: sound.count - before, each: { (block: UnsafeBufferPointer<Float>) in
            let taken = block.prefix(sound.count - filled)
            sound.replaceSubrange(filled..<(filled + taken.count), with: taken)
            filled += taken.count
        })
        guard read else { throw Unreadable() }
        return sound
    }
}
