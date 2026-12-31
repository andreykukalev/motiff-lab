import AVFoundation

/// `BassOctave` as a unit of the audio engine, in the app's own process: it changes the sound in place and holds nothing of
/// it back, so the recording's place on the screen needs nothing of it.
final class BassOctaveUnit: AUAudioUnit {
    let asked = BassOctaveSwitch()
    private var input: AUAudioUnitBusArray?
    private var output: AUAudioUnitBusArray?
    private let work = Work()

    /// What the audio's thread works with, made before the sound runs and let go after it.
    private final class Work: @unchecked Sendable {
        var moving: BassOctave?
        /// Where the sound is taken into when whoever asks for it brings no room of their own.
        var room: AVAudioPCMBuffer?
        /// The channels' buffers as `BassOctave` takes them, written anew with each block.
        let channels = UnsafeMutableBufferPointer<UnsafeMutablePointer<Float>?>.allocate(capacity: 2)

        init() {
            channels.initialize(repeating: nil)
        }

        deinit {
            channels.deallocate()
        }
    }

    private static let component = AudioComponentDescription(
        componentType: kAudioUnitType_Effect, componentSubType: 0x626F_6374, componentManufacturer: 0x4D74_664C,
        componentFlags: AudioComponentFlags.sandboxSafe.rawValue, componentFlagsMask: 0
    )
    private static let registered: Void = AUAudioUnit.registerSubclass(BassOctaveUnit.self, as: component, name: "Motiff Lab: bass octave", version: 1)

    /// A node of the engine with this unit in it; nil when the system makes none, and the sound then does without.
    static func node() async -> AVAudioUnit? {
        _ = registered
        return try? await AVAudioUnit.instantiate(with: component, options: [])
    }

    override init(componentDescription: AudioComponentDescription, options: AudioComponentInstantiationOptions = []) throws {
        try super.init(componentDescription: componentDescription, options: options)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2) else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(kAudioUnitErr_FormatNotSupported))
        }
        input = AUAudioUnitBusArray(audioUnit: self, busType: .input, busses: [try AUAudioUnitBus(format: format)])
        output = AUAudioUnitBusArray(audioUnit: self, busType: .output, busses: [try AUAudioUnitBus(format: format)])
    }

    override var inputBusses: AUAudioUnitBusArray { input ?? super.inputBusses }
    override var outputBusses: AUAudioUnitBusArray { output ?? super.outputBusses }
    override var channelCapabilities: [NSNumber]? { [1, 1, 2, 2] }
    override var canProcessInPlace: Bool { true }

    override func allocateRenderResources() throws {
        try super.allocateRenderResources()
        let format = outputBusses[0].format
        work.room = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: maximumFramesToRender)
        work.moving = BassOctave(rate: format.sampleRate, channels: Int(format.channelCount), asked: asked)
    }

    override func deallocateRenderResources() {
        super.deallocateRenderResources()
        work.moving = nil
        work.room = nil
    }

    override var internalRenderBlock: AUInternalRenderBlock {
        { [work, asked] flags, time, frames, _, output, _, pull in
            guard let pull else { return kAudioUnitErr_NoConnection }
            guard let moving = work.moving, let room = work.room, frames <= room.frameCapacity else { return kAudioUnitErr_Uninitialized }
            let buffers = UnsafeMutableAudioBufferListPointer(output)
            let count = min(buffers.count, work.channels.count)
            for channel in 0..<count where buffers[channel].mData == nil {
                buffers[channel].mData = UnsafeMutableRawPointer(room.floatChannelData?[channel])
                buffers[channel].mDataByteSize = frames * UInt32(MemoryLayout<Float>.size)
            }
            let status = pull(flags, time, frames, 0, output)
            guard status == noErr else { return status }
            for channel in 0..<count {
                work.channels[channel] = buffers[channel].mData?.assumingMemoryBound(to: Float.self)
            }
            moving.run(UnsafeBufferPointer(rebasing: work.channels[..<count]), frames: Int(frames))
            // The low notes ring on a little into a silence.
            if asked.on { flags.pointee.remove(.unitRenderAction_OutputIsSilence) }
            return noErr
        }
    }
}
