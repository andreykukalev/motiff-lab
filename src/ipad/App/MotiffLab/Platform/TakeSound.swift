import AVFoundation

/// A take's sound: as it is recorded, whole samples of one channel one after another with nothing round them, so whatever is written is
/// there however the app ends; and as it is kept, AAC.
enum TakeSound {
    /// Samples a second.
    static let rate = 48_000.0
    /// The samples encoded at a time.
    private static let chunk = 1 << 16
    private static let thousand = 1000.0

    /// The samples as they are written.
    static func data(_ samples: [Float]) -> Data {
        samples.map { Int16(max(-1, min(1, $0)) * Float(Int16.max)) }.withUnsafeBufferPointer { Data(buffer: $0) }
    }

    /// Makes the sound kept at `file` of what was recorded at `heard`, anew where there is one; how long it is in milliseconds, 0 and no file for nothing
    /// heard. Off the main thread.
    static func encode(_ heard: URL, to file: URL) throws -> Int {
        try? FileManager.default.removeItem(at: file)
        let source = try FileHandle(forReadingFrom: heard)
        defer { try? source.close() }
        guard try source.seekToEnd() >= UInt64(MemoryLayout<Int16>.size) else { return 0 }
        try source.seek(toOffset: 0)
        do {
            return Int((Double(try write(source, to: file)) / rate * thousand).rounded())
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }
    }

    /// The samples written; the file is whole once this returns and lets it go.
    private static func write(_ source: FileHandle, to file: URL) throws -> Int {
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: rate, AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        let sound = try AVAudioFile(forWriting: file, settings: settings, commonFormat: .pcmFormatInt16, interleaved: false)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: sound.processingFormat, frameCapacity: AVAudioFrameCount(chunk)),
              let channel = buffer.int16ChannelData?[0] else { throw CocoaError(.fileWriteUnknown) }
        var written = 0
        while let data = try source.read(upToCount: chunk * MemoryLayout<Int16>.size), data.count >= MemoryLayout<Int16>.size {
            // A last sample cut in two is no sample.
            let count = data.count / MemoryLayout<Int16>.size
            _ = data.copyBytes(to: UnsafeMutableBufferPointer(start: channel, count: count))
            buffer.frameLength = AVAudioFrameCount(count)
            try sound.write(from: buffer)
            written += count
        }
        return written
    }
}
