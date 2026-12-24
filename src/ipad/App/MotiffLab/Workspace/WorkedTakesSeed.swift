import AVFoundation

#if DEBUG
/// `-ml-screens-takes` (the UI tests' walk, Debug builds only): the recordings of oneself that «К Элизе» of
/// `WorkedPieceSeed` has, since the simulator has no one to play into its microphone: the second phrase yesterday with
/// the metronome and today without it, its bars 5–6 alone today, and the first phrase two days ago. Each is a tone in the
/// recorder's own format, kept as the recorder keeps a take (`TakesStore.add`), so the panel, the waves and the trace of
/// the work read them as any other.
enum WorkedTakesSeed {
    private struct Played {
        let place: Range<Int>
        let seconds: Int
        /// How often its loudness swells, in seconds: each take has a wave of its own.
        let swell: Double
        /// How long ago it was recorded, in seconds.
        let ago: TimeInterval
        var click: TakeClick?
    }

    private static let day: TimeInterval = 86_400
    private static let played = [
        Played(place: 0..<2880, seconds: 6, swell: 3, ago: 2 * day),
        Played(place: 2880..<5760, seconds: 9, swell: 4, ago: day,
               click: TakeClick(bpm: 101, beats: 3, pattern: ClickPattern(what: .beat).kept, offset: 0)),
        Played(place: 3120..<4560, seconds: 4, swell: 2, ago: 600),
        Played(place: 2880..<5760, seconds: 7, swell: 2.5, ago: 60),
    ]

    static func make(of project: String) async {
        await Task.detached(priority: .userInitiated) {
            for take in played {
                guard let file = tone(seconds: take.seconds, swell: take.swell) else { continue }
                _ = TakesStore.standard.add(file, to: project, place: take.place, milliseconds: take.seconds * 1000,
                                            recorded: Date(timeIntervalSinceNow: -take.ago), click: take.click)
            }
        }.value
    }

    /// A tone in a file of its own in the iPad's temporary folder, as TakeRecorder leaves a take; nil when it cannot be
    /// written. The walk's microphone's too (`WalkMicrophone`).
    static func tone(seconds: Int, swell: Double) -> URL? {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).m4a")
        guard (try? write(RecordingSeed.tone(seconds: seconds, swell: swell), to: file)) != nil else { return nil }
        return file
    }

    /// `samples` at `file` in AAC, as TakeRecorder writes a take.
    private static func write(_ samples: [Int16], to file: URL) throws {
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: RecordingSound.sampleRate, AVNumberOfChannelsKey: 1,
        ]
        let sound = try AVAudioFile(forWriting: file, settings: settings, commonFormat: .pcmFormatInt16, interleaved: false)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: sound.processingFormat, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.int16ChannelData?[0] else { throw CocoaError(.fileWriteUnknown) }
        for (index, sample) in samples.enumerated() { channel[index] = sample }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        try sound.write(from: buffer)
    }
}
#endif
