import AVFoundation
import SwiftUI
import XCTest

@testable import MotiffLab

/// What a sound that came and a video's sound wait for the first time in a run of the app, part by part: the first class
/// of the suite. It prints the times and asserts nothing. A diagnostic for one run; it goes before the review.
@MainActor
final class AAColdIntakeTests: XCTestCase {
    private let clock = ContinuousClock()

    private func tell(_ name: String, _ took: Duration) {
        print("OPEN-AND-ENGRAVE cold intake \(name): \(took)")
    }

    func testTheFirstTimeOfEachPart() async throws {
        let made = clock.now
        let sound = try intakeTone(50_000, named: "Lesson.wav")
        tell("seed-wav", clock.now - made)
        for pass in 1...2 {
            var start = clock.now
            _ = await RecordingIntake.isProtected(sound)
            tell("sound protected \(pass)", clock.now - start)
            start = clock.now
            _ = await Task.detached(priority: .userInitiated) { OriginalSounds.milliseconds(of: sound) }.value
            tell("sound length \(pass)", clock.now - start)
            start = clock.now
            _ = await RecordingIntake.check(sound)
            tell("sound check whole \(pass)", clock.now - start)
        }
        try dialogs(sound)
        let packed = try await aac(sound)
        for (name, file) in [("wav", sound), ("m4a", packed), ("mp4", try intakeVideo())] {
            for pass in 1...2 {
                try await parts(of: file, "\(name) \(pass)")
            }
        }
    }

    private func dialogs(_ sound: URL) throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert
        defer { window.isHidden = true }
        window.isHidden = false
        func shown(_ name: String, _ view: some View) {
            for pass in 1...2 {
                let took = clock.measure {
                    window.rootViewController = UIHostingController(rootView: view)
                    window.layoutIfNeeded()
                    CATransaction.flush()
                }
                tell("dialog \(name) \(pass)", took)
            }
        }
        let text = UIText.of("ru")
        let library = LibraryModel(language: "ru")
        let came = PolkaIntake.Sound(url: sound, name: "Урок.wav", milliseconds: 50_000, origin: .files)
        shown("nothing", Color.clear)
        shown("words", Text("Куда").polkaText(PolkaType.titlePanel))
        shown("scroll", ScrollView { Text("70") })
        shown("card", PolkaIntakeCard(name: "Урок.wav", detail: "0:50"))
        shown("choice", PolkaChoiceRow(title: "Новой пьесой", detail: "Запись", chosen: true) {})
        shown("buttons", PolkaDialogButtons { Button("Отмена") {}.buttonStyle(.polka(.normal)) })
        shown("empty dialog", PolkaDialog(title: "Запись", width: PolkaMeasure.dialogNarrowWidth, close: {}) { EmptyView() } content: { Text("1") } footer: { Text("2") })
        shown("whole", PolkaIntakeSoundDialog(sound: came, intake: PolkaIntake(), library: library, text: text))
    }

    private func aac(_ sound: URL) async throws -> URL {
        let target = sound.deletingLastPathComponent().appendingPathComponent("Packed.m4a")
        let session = try XCTUnwrap(AVAssetExportSession(asset: AVURLAsset(url: sound), presetName: AVAssetExportPresetAppleM4A))
        session.outputURL = target
        session.outputFileType = .m4a
        await session.export()
        return target
    }

    private func parts(of file: URL, _ name: String) async throws {
        var start = clock.now
        _ = await RecordingIntake.isProtected(file)
        tell("video \(name) protected", clock.now - start)
        start = clock.now
        guard case .success(let facts) = await VideoSound.facts(of: file) else { return tell("video \(name) refused", .zero) }
        tell("video \(name) facts", clock.now - start)
        start = clock.now
        let asset = AVURLAsset(url: file)
        let track = try await asset.loadTracks(withMediaType: .audio)
        tell("video \(name) tracks again", clock.now - start)
        let first = try XCTUnwrap(track.first)
        try read(asset, first, length: facts.milliseconds, name)
        for (which, part) in [("whole", VideoSound.partEvery)] {
            start = clock.now
            let levels = await VideoSound.levels(of: file, length: facts.milliseconds)
            tell("video \(name) levels \(which) \(part) n \(levels?.count ?? 0)", clock.now - start)
        }
        let session = VideoSoundSession(video: file, origin: .file)
        start = clock.now
        let waiting = Task { await session.appeared() }
        while session.wave == nil, session.state == .reading { await Task.yield() }
        tell("video \(name) session first wave", clock.now - start)
        await waiting.value
        tell("video \(name) session ready", clock.now - start)
        session.close()
    }

    /// The sound decoded, the system's time apart from ours, told at the first block, 1, 5 and 20 seconds of sound.
    private func read(_ asset: AVURLAsset, _ track: AVAssetTrack, length: Int, _ name: String) throws {
        var start = clock.now
        let reader = try AVAssetReader(asset: asset)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
        ]
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        reader.add(output)
        reader.startReading()
        tell("video \(name) reader made", clock.now - start)
        var levels = VideoSound.Levels(length: length, window: VideoSound.window)
        var system = Duration.zero
        var copying = Duration.zero
        var ours = Duration.zero
        var blocks = 0
        var marks = [0.0, 1, 5, 20]
        while true {
            start = clock.now
            guard let buffer = output.copyNextSampleBuffer() else { break }
            system += clock.now - start
            start = clock.now
            guard let format = CMSampleBufferGetFormatDescription(buffer),
                  let layout = CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee,
                  let block = CMSampleBufferGetDataBuffer(buffer) else { continue }
            let bytes = CMBlockBufferGetDataLength(block)
            var samples = [Int16](repeating: 0, count: bytes / 2)
            samples.withUnsafeMutableBytes { raw in
                _ = CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: raw.count, destination: raw.baseAddress!)
            }
            copying += clock.now - start
            let at = CMSampleBufferGetPresentationTimeStamp(buffer).seconds
            start = clock.now
            levels.add(samples, channels: Int(layout.mChannelsPerFrame), rate: layout.mSampleRate, start: at)
            ours += clock.now - start
            blocks += 1
            while let next = marks.first, at >= next {
                tell("video \(name) read to \(next) s: system \(system) copy \(copying) ours \(ours) blocks \(blocks) rate \(layout.mSampleRate)x\(layout.mChannelsPerFrame)", system + copying + ours)
                marks.removeFirst()
            }
        }
        tell("video \(name) read to the end: system \(system) copy \(copying) ours \(ours) blocks \(blocks)", system + copying + ours)
    }
}
