import AVFoundation

/// The file opened off the main thread, handed to the main actor once.
struct RecordingSoundFile: @unchecked Sendable {
    let file: AVAudioFile

    /// Nil when the iPad reads no sound in the file, or more channels than the unit takes.
    init?(_ url: URL) {
        guard let file = try? AVAudioFile(forReading: url), file.length > 0, file.processingFormat.sampleRate > 0,
              (1...2).contains(file.processingFormat.channelCount) else { return nil }
        self.file = file
    }
}

extension AVAudioFile {
    /// A stretch of the file read whole; nil for an empty one, and where it cannot be read.
    func buffer(of stretch: Range<Int64>) -> AVAudioPCMBuffer? {
        let count = AVAudioFrameCount(clamping: stretch.count)
        guard count > 0, let buffer = AVAudioPCMBuffer(pcmFormat: processingFormat, frameCapacity: count) else { return nil }
        framePosition = stretch.lowerBound
        guard (try? read(into: buffer, frameCount: count)) != nil else { return nil }
        return buffer
    }
}

extension AVAudioPCMBuffer {
    /// `frames` of silence in the file's format, for the node to play out the stretch unit; nil when none can be made.
    static func silence(lasting frames: Int64, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(clamping: max(1, frames))) else { return nil }
        buffer.frameLength = buffer.frameCapacity
        for channel in UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList) {
            if let data = channel.mData { memset(data, 0, Int(channel.mDataByteSize)) }
        }
        return buffer
    }
}
