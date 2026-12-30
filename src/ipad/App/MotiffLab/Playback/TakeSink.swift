import AVFoundation

/// Where the microphone's sound goes while a take is recorded: from the moment asked for (`begin`) into the take's file (`TakeSound`), one channel, the
/// stretches between two pauses spliced (`TakeSplice`). `hear` comes on the thread the engine gives the sound on, all else from the
/// main one.
final class TakeSink: @unchecked Sendable {
    private let lock = NSLock()
    private let handle: FileHandle
    /// Called once where the sound can be written no more (no room).
    private let full: @Sendable () -> Void
    private var splice = TakeSplice(rate: TakeSound.rate)
    private var converter: AVAudioConverter?
    /// The moment sound is written from, in the system's seconds; nil while none is.
    private var from: Double?
    /// Bytes.
    private var written = 0

    /// Nil where no file can be made at `file`.
    init?(_ file: URL, full: @escaping @Sendable () -> Void) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard FileManager.default.createFile(atPath: file.path, contents: nil), let handle = try? FileHandle(forWritingTo: file) else { return nil }
        self.handle = handle
        self.full = full
    }

    /// The system's seconds now, as the sound's moments are told.
    static var now: Double { AVAudioTime.seconds(forHostTime: mach_absolute_time()) }

    /// Sound is written from `moment` on.
    func begin(at moment: Double) { lock.withLock { from = moment } }

    /// The stretch ends here; nothing is written until `begin`.
    func pause() {
        lock.withLock {
            cut()
            from = nil
        }
    }

    /// The microphone is another one, or was away for a moment: what comes next is a stretch of its own, written on.
    func part() { lock.withLock(cut) }

    /// Nothing is kept of what was written.
    func empty() {
        lock.withLock {
            _ = splice.end()
            (from, written) = (nil, 0)
            try? handle.truncate(atOffset: 0)
        }
    }

    /// Everything is written and the file let go; whether anything is in it.
    func close() -> Bool {
        lock.withLock {
            cut()
            from = nil
            try? handle.close()
            return written > 0
        }
    }

    /// `buffer`, heard from `moment` on.
    func hear(_ buffer: AVAudioPCMBuffer, at moment: Double) {
        lock.withLock {
            guard let from else { return }
            let late = from - moment
            guard late * buffer.format.sampleRate < Double(buffer.frameLength) else { return }
            write(splice.take(Array(samples(of: buffer).dropFirst(max(Int(late * TakeSound.rate), 0)))))
        }
    }

    private func cut() {
        write(splice.end())
        converter = nil
    }

    private func write(_ samples: [Float]) {
        guard !samples.isEmpty else { return }
        let data = TakeSound.data(samples)
        do {
            try handle.write(contentsOf: data)
            written += data.count
        } catch {
            // Never half a sample: whatever is written on would be noise.
            try? handle.truncate(atOffset: UInt64(written))
            if from != nil { full() }
            from = nil
        }
    }

    /// The buffer's sound in one channel at the file's rate.
    private func samples(of buffer: AVAudioPCMBuffer) -> [Float] {
        if converter?.inputFormat != buffer.format {
            converter = AVAudioFormat(standardFormatWithSampleRate: TakeSound.rate, channels: 1).flatMap { AVAudioConverter(from: buffer.format, to: $0) }
            // An interface with several inputs: the one played into is not known, so all of them.
            converter?.downmix = true
        }
        /// Room for what the converter held back before.
        let spare = 1024.0
        guard let converter, let output = AVAudioPCMBuffer(
            pcmFormat: converter.outputFormat, frameCapacity: AVAudioFrameCount(Double(buffer.frameLength) * TakeSound.rate / buffer.format.sampleRate + spare)
        ) else { return [] }
        var given = false
        converter.convert(to: output, error: nil) { _, state in
            state.pointee = given ? .noDataNow : .haveData
            defer { given = true }
            return given ? nil : buffer
        }
        guard let channel = output.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: channel, count: Int(output.frameLength)))
    }
}
