import AVFoundation
import QuartzCore

/// The playback engine on the audio thread, for the player and the Reference's own sound: messages from the main thread
/// wait in an inbox until the next block, and the engine's reports wait in an outbox, each stamped with the time its
/// frame was rendered.
final class EngineRenderer: @unchecked Sendable {
    struct Stamped: Sendable {
        var report: EngineReport
        var at: CFTimeInterval
    }

    let sampleRate: Double
    private let engine: PlaybackEngine
    private let lock = NSLock()
    private var inbox: [EngineMessage] = []
    private var outbox: [Stamped] = []
    private var frame = 0

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        engine = PlaybackEngine(sampleRate: sampleRate)
    }

    func send(_ message: EngineMessage) {
        lock.lock()
        inbox.append(message)
        lock.unlock()
    }

    func takeReports() -> [Stamped] {
        lock.lock()
        defer { lock.unlock() }
        let taken = outbox
        outbox.removeAll(keepingCapacity: true)
        return taken
    }

    /// On the audio thread: the messages since the last block, then the block itself.
    func render(_ buffers: UnsafeMutableAudioBufferListPointer, frames: Int) {
        lock.lock()
        let messages = inbox
        inbox.removeAll(keepingCapacity: true)
        lock.unlock()

        for message in messages {
            engine.handle(message)
        }
        guard let left = buffers.first?.mData?.assumingMemoryBound(to: Float.self) else { return }
        let right = buffers.count > 1 ? buffers[1].mData?.assumingMemoryBound(to: Float.self) : nil
        let blockFrame = frame
        engine.render(left, right, frames: frames, blockFrame: blockFrame)
        frame += frames

        let reports = engine.takeReports()
        guard !reports.isEmpty else { return }
        let now = CACurrentMediaTime()
        let stamped = reports.map { report -> Stamped in
            var at = now
            if case .position(let position) = report, position.frame >= 0 {
                // The block is heard from now on; a report inside it is that many frames later.
                at += Double(position.frame - blockFrame) / sampleRate
            }
            return Stamped(report: report, at: at)
        }
        lock.lock()
        outbox.append(contentsOf: stamped)
        if outbox.count > 64 {
            outbox.removeFirst(outbox.count - 64)
        }
        lock.unlock()
    }
}
