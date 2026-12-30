import AVFoundation
import QuartzCore

/// How one sound of a recording is played (canvas ZV-13), in frames of the file: a little earlier than it was heard to start, for a start
/// is heard late, up to as much before the next one, rising and falling so that neither end clicks. Pure arithmetic.
struct RecordingOneSoundCut: Equatable, Sendable {
    /// How much earlier than the starts heard the sound is taken, in milliseconds.
    static let early = 20
    /// How long its end falls to silence, in the listener's milliseconds: 50 to 100 (instruction of 29 December, part 2).
    static let fall = 75
    /// The silence before it sounds again, in the listener's milliseconds, whatever the speed.
    static let pause = 2000
    /// The most of it read at once, in seconds, from its start and to its end: what lies between plays from the file.
    private static let read = 1

    /// The whole sound, as it is cut.
    let whole: Range<Int64>
    /// Read whole, as they rise and fall.
    let head: Range<Int64>
    let tail: Range<Int64>
    private let rising: Double
    private let falling: Double

    /// `sound`: from its start to the next one, in milliseconds, of a file of `frames` frames, `rate` a second, heard at `speed`.
    init(_ sound: Range<Int>, frames: Int64, rate: Double, speed: Double) {
        func frame(_ moment: Int) -> Int64 { min(max(0, RecordingRun.frame(at: Double(moment), rate: rate)), frames) }
        let from = frame(sound.lowerBound - Self.early)
        // Nothing starts at the recording's own end.
        let end = frame(sound.upperBound) >= frames ? frames : frame(sound.upperBound - Self.early)
        whole = from..<max(from, end)
        let most = Int64(rate) * Int64(Self.read)
        head = from..<min(whole.upperBound, from + most)
        tail = max(head.upperBound, whole.upperBound - most)..<whole.upperBound
        rising = PolkaBehavior.soundLoopFade * rate * speed
        falling = Double(Self.fall) / 1000 * rate * speed
    }

    /// How loud a frame of the file is played, from 0 to 1. A sound shorter than its rise and fall has both, one over the other.
    func share(at frame: Int64) -> Float {
        let since = Double(frame - whole.lowerBound), left = Double(whole.upperBound - frame - 1)
        return Float(min(1, since / max(1, rising)) * min(1, left / max(1, falling)))
    }
}

/// One sound of a recording heard once, or again and again with a silence between, through the player's node (`RecordingPlayer.hear(one:)`).
/// It holds only that: which sound, whether it comes again, and the round under way. What else the node plays, the place and the
/// transport are the player's.
@MainActor
final class RecordingOneSound {
    /// What it plays through, as it is now: the speed may have changed what the stretch unit holds.
    struct Way {
        let audio: AVAudioEngine
        let node: AVAudioPlayerNode
        let unit: AVAudioUnitTimePitch
        let file: AVAudioFile
        /// What the unit holds of the file, and the silence that lets it out (`RecordingRun.flush`).
        let held: Int64
        let silence: AVAudioPCMBuffer?
    }

    /// The sound is heard or waits to be heard again.
    var sounds: Bool { sound != nil }
    private var sound: Range<Int>?
    private var again = false
    /// The rounds begun: an end told for an earlier one is dropped.
    private var rounds = 0
    private var began = 0.0
    /// The least the round takes, in seconds.
    private var least = 0.0
    private var waiting: Task<Void, Never>?
    private let way: () -> Way?
    private let over: () -> Void

    /// `over`: the sound was heard and does not come again, or the audio no longer runs.
    init(through way: @escaping () -> Way?, over: @escaping () -> Void) {
        self.way = way
        self.over = over
    }

    func start(_ sound: Range<Int>, again: Bool) {
        self.sound = sound
        self.again = again
        round()
    }

    /// Another sound from the next round on: what sounds now plays to its end.
    func change(to sound: Range<Int>) {
        if self.sound != nil { self.sound = sound }
    }

    /// Whether it comes again after what sounds now; turned off in the silence it is over.
    func comes(again: Bool) {
        self.again = again
        if !again, waiting != nil { finish() }
    }

    /// Silent at once.
    func stop() {
        guard sounds else { return }
        end()
        guard let way = way() else { return }
        way.node.stop()
        way.unit.reset()
    }

    /// The audio route changed and took what was queued: the sound that was heard is heard anew.
    func renew() {
        if sounds, waiting == nil { round() }
    }

    private func finish() {
        stop()
        over()
    }

    private func end() {
        waiting?.cancel()
        (waiting, sound) = (nil, nil)
        rounds += 1
    }

    /// The sound from its start. With no audio to play it, it is over.
    private func round() {
        rounds += 1
        waiting = nil
        guard let sound, let way = way(), way.audio.isRunning, let silence = way.silence else { return finish() }
        let format = way.file.processingFormat
        let cut = RecordingOneSoundCut(sound, frames: way.file.length, rate: format.sampleRate, speed: Double(way.unit.rate))
        guard let head = Self.read(cut.head, of: cut, from: way.file) else { return finish() }
        // Both read before the node goes on to read the file itself.
        let tail = Self.read(cut.tail, of: cut, from: way.file)
        way.node.stop()
        way.node.scheduleBuffer(head)
        let middle = cut.head.upperBound..<cut.tail.lowerBound
        if !middle.isEmpty {
            way.node.scheduleSegment(way.file, startingFrame: middle.lowerBound, frameCount: AVAudioFrameCount(clamping: middle.count), at: nil)
        }
        if let tail { way.node.scheduleBuffer(tail) }
        way.node.scheduleBuffer(silence, at: nil, options: [], completionCallbackType: .dataPlayedBack, completionHandler: Self.told(rounds, to: self))
        way.node.play()
        began = CACurrentMediaTime()
        least = Double(cut.whole.count) / format.sampleRate * 100 / Double(RecordingSpeed.range.upperBound)
    }

    /// A stretch of the file as the sound has it, rising and falling; nil for an empty one, and where the file cannot be read.
    private static func read(_ stretch: Range<Int64>, of cut: RecordingOneSoundCut, from file: AVAudioFile) -> AVAudioPCMBuffer? {
        guard let buffer = file.buffer(of: stretch), let channels = buffer.floatChannelData else { return nil }
        for frame in 0..<Int(buffer.frameLength) {
            let share = cut.share(at: stretch.lowerBound + Int64(frame))
            guard share < 1 else { continue }
            for channel in 0..<Int(buffer.format.channelCount) { channels[channel][frame * buffer.stride] *= share }
        }
        return buffer
    }

    /// Made off the main actor: the node calls back on a thread of its own.
    private nonisolated static func told(_ round: Int, to owner: RecordingOneSound) -> AVAudioPlayerNodeCompletionHandler {
        { [weak owner] _ in
            guard let owner else { return }
            Task { @MainActor in owner.heard(round) }
        }
    }

    /// The round was heard to its end, or the node was emptied by a change of the audio route, which its time does not bear out.
    private func heard(_ round: Int) {
        guard round == rounds, sounds, let way = way(), way.audio.isRunning, CACurrentMediaTime() - began >= least else { return }
        guard again else { return finish() }
        let pause = RecordingRun.wait(RecordingOneSoundCut.pause, flush: Int64(way.silence?.frameLength ?? 0), held: way.held,
                                      rate: way.file.processingFormat.sampleRate, speed: Double(way.unit.rate))
        waiting = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(pause))
            if !Task.isCancelled { self?.round() }
        }
    }
}
