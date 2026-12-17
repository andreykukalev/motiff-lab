import XCTest
@testable import MotiffLab

/// The waveform of a piece that is only its recording (v1.1, finding 29): its columns from the loudness of every 100 ms,
/// and a tap across it putting the sound at the moment under it, kept within the recording.
final class RecordingWaveTests: XCTestCase {
    private func height(_ level: Int) -> Double { RecordingWave.height(of: level) }

    func testEachColumnIsItsLoudestStretchsHeight() {
        let wave = RecordingWave(levels: [0, 100, 50, 200, 0, 0, 400, 100])
        XCTAssertEqual(wave.columns(4), [height(100), height(200), 0, height(400)])
        XCTAssertEqual(wave.columns(1), [height(400)])
        XCTAssertEqual(wave.columns(16).count, 16, "more columns than levels repeat a level")
        XCTAssertEqual(wave.columns(0), [])
        XCTAssertEqual(RecordingWave(levels: []).columns(4), [])
        XCTAssertEqual(RecordingWave(levels: [0, 0]).columns(2), [0, 0], "silence draws no division by nothing")
    }

    /// Andrei, 18.12 (brief 7.26, kit «Запись: отрезок, курсор, скорость»): the wave is drawn in decibels, so a quiet tail
    /// shows: a straight line from the floor, −60 dBFS, to full scale.
    func testALevelStandsAsHighAsItsDecibelsAboveTheFloor() {
        XCTAssertEqual(height(32_768), 1, "full scale is the whole row")
        XCTAssertEqual(height(65_535), 1, "and nothing stands higher")
        XCTAssertEqual(height(3_277), 2.0 / 3, accuracy: 0.001, "−20 dBFS")
        XCTAssertEqual(height(328), 1.0 / 3, accuracy: 0.001, "−40 dBFS")
        XCTAssertEqual(height(104), 1.0 / 6, accuracy: 0.002, "a pedal's tail at −50 dBFS is a sixth of the row, not a dot")
        XCTAssertEqual(height(33), 0, accuracy: 0.002, "−60 dBFS, the floor")
        XCTAssertEqual(height(10), 0, "quieter than the floor")
        XCTAssertEqual(height(0), 0, "silence")
        XCTAssertEqual(RecordingWave(levels: [104, 32_768]).columns(2)[0], height(104), "a quiet level beside a loud one keeps its height")
    }

    func testATapPutsTheSoundAtTheMomentUnderItWithinTheRecording() {
        XCTAssertEqual(RecordingWave.moment(at: 0.5, length: 60_000), 30_000)
        XCTAssertEqual(RecordingWave.moment(at: -0.2, length: 60_000), 0)
        XCTAssertEqual(RecordingWave.moment(at: 1.4, length: 60_000), 60_000)
        XCTAssertEqual(RecordingWave.share(of: 15_000, length: 60_000), 0.25)
        XCTAssertEqual(RecordingWave.share(of: 90_000, length: 60_000), 1)
        XCTAssertEqual(RecordingWave.share(of: 1_000, length: 0), 0, "a recording not loaded yet keeps the cursor at the start")
    }

    /// The waveform is read a block at a time and kept only as its levels (an hour of sound is never held whole), the same
    /// levels as the whole sound read gives.
    func testTheLevelsReadABlockAtATimeAreTheWholeSoundsLevels() async throws {
        let tone = (0..<44_100).map { Int16(Double($0 % 22_050) / 3 * sin(Double($0) * 2 * .pi * 440 / RecordingSound.sampleRate)) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("wave-\(UUID().uuidString).wav")
        try RecordingSound.wav(tone[...]).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let sound = try XCTUnwrap(RecordingSound.read(url))
        let levels = try XCTUnwrap(RecordingSound.levels(of: url))
        XCTAssertEqual(levels, sound.levels(from: 0, to: sound.milliseconds))
        XCTAssertEqual(levels.count, 20, "one level every 100 ms of two seconds")
        let wave = await RecordingWave.read(url)
        XCTAssertEqual(wave?.levels, levels)
        let nothing = FileManager.default.temporaryDirectory.appendingPathComponent("wave-\(UUID().uuidString).wav")
        try Data([1, 2, 3]).write(to: nothing)
        defer { try? FileManager.default.removeItem(at: nothing) }
        XCTAssertNil(RecordingSound.levels(of: nothing), "a file with no sound the iPad reads")
    }

    func testVoiceOverStepsThroughTheRecordingFiveSecondsAtATime() {
        XCTAssertEqual(RecordingWave.step, 5_000)
    }

    /// 2.0 stage 2 (B-146, the segment drawn large): any stretch of the recording in columns, each as high as its level,
    /// whatever else the stretch holds; what lies before the start or past the end is silent.
    func testAnyStretchIsDrawnInColumnsAtTheHeightsOfTheirLevels() {
        let wave = RecordingWave(levels: [0, 100, 50, 200, 0, 0, 400, 100])
        XCTAssertEqual(wave.window, 100, "a level every 100 ms unless said")
        XCTAssertEqual(wave.columns(2, from: 100, to: 300), [height(100), height(50)])
        XCTAssertEqual(wave.columns(8, from: 0, to: 800), wave.columns(8), "the whole recording is the stretch from its start to its end")
        XCTAssertEqual(wave.columns(4, from: 600, to: 1_000), [height(400), height(100), 0, 0], "past the end")
        XCTAssertEqual(wave.columns(4, from: -200, to: 200), [0, 0, 0, height(100)], "before the start")
        XCTAssertEqual(wave.columns(1, from: -100, to: 250), [height(100)], "a column across the start takes what the recording has under it")
        XCTAssertEqual(wave.columns(4, from: 300, to: 400), Array(repeating: height(200), count: 4), "closer than a level, the level repeats")
        XCTAssertEqual(wave.columns(3, from: 500, to: 500), [], "no stretch")
        XCTAssertEqual(wave.columns(3, from: 500, to: 100), [])
        let fine = RecordingWave(levels: [10, 20, 30, 40, 50], window: RecordingWave.fine)
        XCTAssertEqual(fine.columns(5, from: 0, to: 100), [10, 20, 30, 40, 50].map(height), "a level every 20 ms")
        XCTAssertEqual(fine.columns(1, from: 40, to: 80), [height(40)])
    }

    /// A tone growing through each of its two seconds, on disk in a folder of its own; both go after the test.
    private func sound() throws -> URL {
        let tone = (0..<44_100).map { Int16(Double($0 % 22_050) / 3 * sin(Double($0) * 2 * .pi * 440 / RecordingSound.sampleRate)) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("wave-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("take.wav")
        try RecordingSound.wav(tone[...]).write(to: url)
        return url
    }

    /// 2.0 stage 2: the recording's screen reads a level every 20 ms, five for each of the waveform's 100 ms.
    func testFineLevelsAreTheSameSoundReadFiveTimesAsOften() throws {
        let url = try sound()
        let coarse = try XCTUnwrap(RecordingSound.levels(of: url))
        let fine = try XCTUnwrap(RecordingSound.levels(of: url, every: RecordingWave.fine))
        XCTAssertEqual(fine.count, 100, "one level every 20 ms of two seconds")
        for (index, level) in coarse.enumerated() {
            let five = fine[index * 5..<index * 5 + 5]
            XCTAssertEqual(Double(level), Double(five.reduce(0, +)) / 5, accuracy: 1, "the level of 100 ms is the mean of its five")
        }
    }

    /// 2.0 stage 2: the levels are kept on this iPad for the sound they were read from, outside the folder its sound is
    /// found in (`OriginalSounds.file` lists it), and read again when the file is another or what is kept is damaged.
    func testTheLevelsAreKeptOnTheDeviceForTheSoundTheyWereReadFrom() async throws {
        let url = try sound()
        let kept = url.deletingLastPathComponent().appendingPathComponent("kept", isDirectory: true)
        let fine = RecordingWave.fine
        XCTAssertNil(RecordingLevelsCache.levels(of: url, every: fine, in: kept), "nothing is kept before the first reading")
        let read = await RecordingWave.read(url, every: fine, kept: kept)
        let wave = try XCTUnwrap(read)
        XCTAssertEqual(wave.window, fine)
        XCTAssertEqual(wave.levels, RecordingSound.levels(of: url, every: fine))
        XCTAssertEqual(RecordingLevelsCache.levels(of: url, every: fine, in: kept), wave.levels, "kept as they were read")
        XCTAssertNil(RecordingLevelsCache.levels(of: url, every: 100, in: kept), "each window is kept on its own")
        let beside = try FileManager.default.contentsOfDirectory(at: url.deletingLastPathComponent(), includingPropertiesForKeys: nil)
        XCTAssertEqual(Set(beside.map(\.lastPathComponent)), ["take.wav", "kept"], "nothing is written beside the sound")

        RecordingLevelsCache.keep([7, 0, 65_535, 70_000], of: url, every: fine, in: kept)
        let again = await RecordingWave.read(url, every: fine, kept: kept)
        XCTAssertEqual(again?.levels, [7, 0, 65_535, 65_535], "the next opening takes what is kept and reads no sound; a level is kept in 16 bits")
        let alone = await RecordingWave.read(url, every: fine, kept: nil)
        XCTAssertEqual(alone, wave, "with nowhere to keep them the levels are read")

        try Data([9, 9, 9]).write(to: try XCTUnwrap(FileManager.default.contentsOfDirectory(at: kept, includingPropertiesForKeys: nil).first))
        XCTAssertNil(RecordingLevelsCache.levels(of: url, every: fine, in: kept), "a damaged file keeps nothing")
        let repaired = await RecordingWave.read(url, every: fine, kept: kept)
        XCTAssertEqual(repaired, wave, "and the levels are read and kept again")

        try RecordingSound.wav(ArraySlice(repeating: 900, count: 11_025)).write(to: url)
        XCTAssertNil(RecordingLevelsCache.levels(of: url, every: fine, in: kept), "another file under the same name: not its levels")
        let other = await RecordingWave.read(url, every: fine, kept: kept)
        XCTAssertEqual(other?.levels.count, 25, "read from the new sound")
    }
}
