import AVFoundation

/// An instrument the player sounds with: its MP3 samples and `<folder>/<folder>.json` (each sample's note and tuning
/// correction), copied into the app from `src/shared/wwwroot/audio/<folder>`.
enum Instrument: String, Sendable {
    /// Salamander Grand Piano V3 by Alexander Holm, CC BY 3.0 (tools/piano): 30 samples from A0 to C8. What plays by
    /// default.
    case piano
    /// A steel-string acoustic guitar, FluidR3's samples in MuseScore_General, MIT (tools/guitar): 9 samples from E2 to
    /// E5. The guitar view plays its version with it (v1.9 з-1).
    case guitar

    /// The attack starts where the sample first rises above this share of its peak; encoders add silence before it.
    private static let onsetThreshold: Float = 0.003
    private static let onsetLeadSeconds = 0.002

    /// The samples read already, for every player after the first: each screen's player read them again (about 1.7 s of
    /// every switch to the notes, run 47577473137). The system takes them back when memory runs short; they are read again.
    private static let read = NSCache<NSString, ReadSamples>()

    /// The instrument's samples: those read already, else read from the app's files (`load`) and kept; slow the first
    /// time, so off the main thread.
    func samples() throws -> [SampleRegion] {
        if let kept = Self.read.object(forKey: rawValue as NSString) { return kept.regions }
        let regions = try load()
        Self.read.setObject(ReadSamples(regions), forKey: rawValue as NSString)
        return regions
    }

    /// Reads and decodes the instrument's samples from the app's files; slow, so off the main thread.
    func load(bundle: Bundle = .main) throws -> [SampleRegion] {
        let name = rawValue
        guard let folder = bundle.url(forResource: name, withExtension: nil),
              let manifest = try JSONSerialization.jsonObject(with: Data(contentsOf: folder.appendingPathComponent("\(name).json"))) as? [String: Any],
              let samples = manifest["samples"] as? [[String: Any]], !samples.isEmpty
        else { throw PlayerError(message: "The \(name) samples are missing from the app.") }

        return try samples.map { sample in
            guard let file = sample["file"] as? String, let pitch = (sample["pitch"] as? NSNumber)?.intValue else {
                throw PlayerError(message: "\(name).json lists a sample without its file or note.")
            }
            let audio = try AVAudioFile(forReading: folder.appendingPathComponent(file))
            let format = audio.processingFormat
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(audio.length)) else {
                throw PlayerError(message: "The \(name) sample \(file) could not be read.")
            }
            try audio.read(into: buffer)
            return SampleRegion(
                pitch: pitch,
                tuneCents: (sample["tuneCents"] as? NSNumber)?.doubleValue ?? 0,
                data: Self.trimmedToOnset(buffer),
                sampleRate: format.sampleRate
            )
        }
    }

    /// A mono copy of the decoded sample from just before its attack, so every note starts on time.
    static func trimmedToOnset(_ buffer: AVAudioPCMBuffer) -> [Float] {
        guard let channels = buffer.floatChannelData else { return [] }
        let count = Int(buffer.frameLength)
        let channelCount = Int(buffer.format.channelCount)
        var peak: Float = 0
        for c in 0..<channelCount {
            for i in 0..<count { peak = max(peak, abs(channels[c][i])) }
        }

        let threshold = peak * onsetThreshold
        var onset = 0
        search: for i in 0..<count {
            for c in 0..<channelCount where abs(channels[c][i]) > threshold {
                onset = i
                break search
            }
        }

        let start = max(0, onset - Int((onsetLeadSeconds * buffer.format.sampleRate).rounded()))
        var mono = [Float](repeating: 0, count: count - start)
        for c in 0..<channelCount {
            for i in 0..<mono.count { mono[i] += channels[c][start + i] / Float(channelCount) }
        }
        return mono
    }
}

/// An instrument's samples as `Instrument.samples` keeps them (an object, as the cache holds).
private final class ReadSamples: @unchecked Sendable {
    let regions: [SampleRegion]

    init(_ regions: [SampleRegion]) {
        self.regions = regions
    }
}
