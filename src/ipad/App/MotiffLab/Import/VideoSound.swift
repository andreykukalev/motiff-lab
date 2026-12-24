import Accelerate
import AVFoundation
import Foundation

/// The sound of a video (2.0 stage 2; brief 4.1.13, 4.12.3, 7.21; canvas B-152; Andrei's answer 4 of 16 December): a
/// video is only what carries a sound. Here the iPad reads what the video's sound is (how long, when it was shot,
/// whether it may be read at all), how loud it is along its length for the wave the musician marks a stretch on, and
/// writes the sound of that stretch alone as an .m4a file, which is then an ordinary recording. All on this iPad;
/// the video is only read, never written, kept or shown.
enum VideoSound {
    /// What the iPad knows of a video's sound before it reads it: the video's length in whole milliseconds and when
    /// it was shot, as its file says (nil when it does not).
    struct Facts: Equatable, Sendable {
        let milliseconds: Int
        let made: Date?
    }

    /// The window the video's wave is read at, in milliseconds: the whole sound is drawn in one row, never close.
    static let window = 100
    /// How much sound is read between two looks at the levels so far, in milliseconds: the first wave shows after
    /// the first, long before an hour's concert is read whole.
    static let partEvery = 20_000
    /// About the bytes a millisecond of the .m4a takes, for the free space asked before a stretch is written.
    static let bytesAMillisecond: Int64 = 40

    /// What the video's sound is, or why it cannot be taken: protected, no sound in it, or not read.
    static func facts(of url: URL) async -> Result<Facts, RecordingIntake.Refusal> {
        let lent = url.startAccessingSecurityScopedResource()
        defer { if lent { url.stopAccessingSecurityScopedResource() } }
        if await RecordingIntake.isProtected(url) { return .failure(.protected) }
        let asset = AVURLAsset(url: url)
        do {
            let tracks = try await asset.loadTracks(withMediaType: .audio)
            guard !tracks.isEmpty else { return .failure(.noSound) }
            let duration = try await asset.load(.duration)
            guard duration.isNumeric, duration.seconds > 0 else { return .failure(.unreadable) }
            var made: Date?
            if let item = try? await asset.load(.creationDate) { made = try? await item.load(.dateValue) }
            return .success(Facts(milliseconds: Int((duration.seconds * 1000).rounded()), made: made))
        } catch {
            return .failure(.unreadable)
        }
    }

    /// How loud the video's sound is every `window` milliseconds over its `length`, as a recording's levels are (the
    /// mean size of its samples), read off the main thread a block at a time and let go; `part` gets the levels read so
    /// far every `partEvery` of sound, those not read yet 0. Nil when the iPad cannot read the sound.
    static func levels(of url: URL, length: Int, every window: Int = window, part: (@Sendable ([Int]) -> Void)? = nil) async -> [Int]? {
        let asset = AVURLAsset(url: url)
        let lent = url.startAccessingSecurityScopedResource()
        defer { if lent { url.stopAccessingSecurityScopedResource() } }
        guard let track = try? await asset.loadTracks(withMediaType: .audio).first else { return nil }
        let reading = Task.detached(priority: .userInitiated) { read(asset, track, length: length, window: max(1, window), part: part) }
        return await withTaskCancellationHandler { await reading.value } onCancel: { reading.cancel() }
    }

    /// The levels summed as the sound is read: for each window the sum of its frames' loudness and how many frames.
    struct Levels {
        private var sums: [Double]
        private var counts: [Int]
        let window: Int

        init(length: Int, window: Int) {
            self.window = max(1, window)
            let count = max(1, (max(0, length) + self.window - 1) / self.window)
            sums = [Double](repeating: 0, count: count)
            counts = [Int](repeating: 0, count: count)
        }

        /// A block of 16-bit samples, `channels` side by side in each frame at `rate` frames a second, that starts
        /// `start` seconds into the sound. A frame before the start or past the length is left out. Summed a window at a
        /// time by Accelerate: a loop over the samples cost most of the wait for the first wave in a debug build (#1283).
        mutating func add(_ samples: [Int16], channels: Int, rate: Double, start: Double) {
            guard channels > 0, rate > 0 else { return }
            let first = start.isFinite ? start * 1000 : 0
            let frames = samples.count / channels
            let loudness = vDSP.integerToFloatingPoint(samples, floatingPointType: Float.self)
            /// The first frame at or after a moment.
            func frame(at moment: Double) -> Int { Int(min(Double(frames), ((moment - first) * rate / 1000).rounded(.up))) }
            var from = max(0, frame(at: 0))
            while from < frames {
                let at = Int(first + Double(from) * 1000 / rate) / window
                guard at < sums.count else { break }
                let to = max(from + 1, frame(at: Double((at + 1) * window)))
                sums[at] += Double(vDSP.sumOfMagnitudes(loudness[from * channels..<to * channels])) / Double(channels)
                counts[at] += to - from
                from = to
            }
        }

        var levels: [Int] {
            zip(sums, counts).map { sum, count in count > 0 ? Int((sum / Double(count)).rounded()) : 0 }
        }
    }

    /// The sound's track decoded to 16-bit samples as its own rate and channels are, a buffer at a time.
    private static func read(_ asset: AVURLAsset, _ track: AVAssetTrack, length: Int, window: Int, part: (@Sendable ([Int]) -> Void)?) -> [Int]? {
        guard let reader = try? AVAssetReader(asset: asset) else { return nil }
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
        ]
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { return nil }
        reader.add(output)
        guard reader.startReading() else { return nil }
        var levels = Levels(length: length, window: window)
        var told = 0.0
        var read = false
        while let buffer = output.copyNextSampleBuffer() {
            if Task.isCancelled {
                reader.cancelReading()
                return nil
            }
            guard let block = samples(of: buffer) else { continue }
            levels.add(block.samples, channels: block.channels, rate: block.rate, start: block.start)
            read = true
            if let part, block.start * 1000 - told >= Double(partEvery) {
                told = block.start * 1000
                part(levels.levels)
            }
        }
        return read && reader.status != .failed ? levels.levels : nil
    }

    /// A decoded buffer's samples with their layout and where they start in the sound; nil for one with none.
    private static func samples(of buffer: CMSampleBuffer) -> (samples: [Int16], channels: Int, rate: Double, start: Double)? {
        guard let format = CMSampleBufferGetFormatDescription(buffer),
              let layout = CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee,
              let block = CMSampleBufferGetDataBuffer(buffer) else { return nil }
        let bytes = CMBlockBufferGetDataLength(block)
        var samples = [Int16](repeating: 0, count: bytes / MemoryLayout<Int16>.size)
        guard !samples.isEmpty else { return nil }
        let copied = samples.withUnsafeMutableBytes { raw -> OSStatus in
            guard let base = raw.baseAddress else { return -1 }
            return CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: raw.count, destination: base)
        }
        guard copied == kCMBlockBufferNoErr else { return nil }
        return (samples, Int(layout.mChannelsPerFrame), layout.mSampleRate, CMSampleBufferGetPresentationTimeStamp(buffer).seconds)
    }

    /// The video's sound alone, on the video's own time, for the player that lets the musician listen: the app plays
    /// and shows no picture (brief 4.1.13). Nil when the sound cannot be read.
    static func soundOnly(of url: URL) async -> AVAsset? {
        let asset = AVURLAsset(url: url)
        guard let track = try? await asset.loadTracks(withMediaType: .audio).first,
              let range = try? await track.load(.timeRange) else { return nil }
        let composition = AVMutableComposition()
        guard let sound = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid),
              (try? sound.insertTimeRange(range, of: track, at: range.start)) != nil else { return nil }
        return composition
    }

    /// The sound of the video from one moment to another, in milliseconds, written as `<name>.m4a` in a new folder
    /// under the temporary folder (the caller removes the folder once a piece has its copy), or why there is none: no
    /// free space for it, said plainly, or the iPad could not write it. Only the sound is written, only that stretch.
    /// The task cancelled (the dialog's «Отмена») stops the writing, and nothing of it is left.
    /// E-video-8 (docs/ui-edge-cases.md).
    static func extract(_ url: URL, from: Int, to: Int, name: String) async -> Result<URL, RecordingIntake.Refusal> {
        let lent = url.startAccessingSecurityScopedResource()
        defer { if lent { url.stopAccessingSecurityScopedResource() } }
        guard to > from else { return .failure(.unreadable) }
        if RecordingIntake.lacksSpace(for: Int64(to - from) * bytesAMillisecond) { return .failure(.noSpace) }
        guard let session = AVAssetExportSession(asset: AVURLAsset(url: url), presetName: AVAssetExportPresetAppleM4A) else {
            return .failure(.unreadable)
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("video-sound-\(UUID().uuidString)", isDirectory: true)
        guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return .failure(.noSpace) }
        let target = folder.appendingPathComponent(name).appendingPathExtension("m4a")
        session.outputURL = target
        session.outputFileType = .m4a
        session.timeRange = CMTimeRange(start: time(from), end: time(to))
        if !Task.isCancelled {
            await withTaskCancellationHandler { await session.export() } onCancel: { session.cancelExport() }
        }
        guard session.status == .completed, !Task.isCancelled else {
            try? FileManager.default.removeItem(at: folder)
            return .failure(isOutOfSpace(session.error) ? .noSpace : .unreadable)
        }
        return .success(target)
    }

    /// A moment in whole milliseconds as AVFoundation counts time.
    static func time(_ milliseconds: Int) -> CMTime {
        CMTime(value: CMTimeValue(milliseconds), timescale: 1000)
    }

    /// Whether writing failed for want of free space, as AVFoundation or the file system says it.
    static func isOutOfSpace(_ error: Error?) -> Bool {
        guard let error = error as NSError? else { return false }
        if error.domain == AVFoundationErrorDomain, error.code == AVError.Code.diskFull.rawValue { return true }
        if error.domain == NSCocoaErrorDomain, error.code == NSFileWriteOutOfSpaceError { return true }
        return (error.userInfo[NSUnderlyingErrorKey] as? Error).map(isOutOfSpace) ?? false
    }
}
