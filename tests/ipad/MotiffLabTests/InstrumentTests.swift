import XCTest

@testable import MotiffLab

/// The instruments the player sounds with (v1.9 з-1): their samples as the app reads them, and another instrument chosen
/// while the music plays.
@MainActor
final class InstrumentTests: XCTestCase {
    /// Each sample is longer than `seconds` and trimmed to its attack: the sound starts within its first 5 ms.
    private func assertTrimmed(_ regions: [SampleRegion], longerThan seconds: Double) {
        for region in regions {
            XCTAssertGreaterThan(region.data.count, Int(region.sampleRate * seconds), "sample \(region.pitch) is long enough")
            let peak = region.data.map(abs).max() ?? 0
            let start = region.data.firstIndex { abs($0) > peak * 0.003 } ?? .max
            XCTAssertLessThan(start, Int(region.sampleRate * 0.005), "sample \(region.pitch)")
        }
    }

    /// The root mean square of a sample's first half second, where the guitar was set to the piano's loudness.
    private func loudness(_ region: SampleRegion) -> Double {
        let start = region.data.prefix(Int(region.sampleRate * 0.5))
        return sqrt(start.reduce(0.0) { $0 + Double($1) * Double($1) } / Double(max(1, start.count)))
    }

    func testThePianoIsTheWebAppsThirtySamples() throws {
        let regions = try Instrument.piano.load()
        XCTAssertEqual(regions.count, 30)
        XCTAssertEqual(regions.first?.pitch, 21)
        XCTAssertEqual(regions.last?.pitch, 108)
        assertTrimmed(regions, longerThan: 1)
    }

    /// The samples are read once for the app (v1.12 switch-speed): a second player gets the very samples the first read,
    /// not a new reading of the files, which took about 1.7 s of every switch to the notes.
    func testTheSamplesAreReadOncePerApp() throws {
        let first = try Instrument.piano.samples()
        let second = try Instrument.piano.samples()
        XCTAssertEqual(first.count, 30)
        let same = zip(first, second).allSatisfy { one, other in
            one.data.withUnsafeBufferPointer { a in other.data.withUnsafeBufferPointer { b in a.baseAddress == b.baseAddress } }
        }
        XCTAssertTrue(same, "the second player's samples are the first's, not read again")
    }

    /// The steel-string guitar (tools/guitar): a sample every four or five semitones from E2 to E5, its strings' range.
    func testTheGuitarIsNineSamplesFromE2ToE5() throws {
        let regions = try Instrument.guitar.load()
        XCTAssertEqual(regions.map(\.pitch), [40, 45, 50, 55, 59, 64, 69, 71, 76])
        assertTrimmed(regions, longerThan: 2)
    }

    /// The guitar sounds as loud as the piano: each sample's start within 1.5 dB of the piano's median over E2 to B5.
    func testTheGuitarIsAsLoudAsThePiano() throws {
        let piano = try Instrument.piano.load().filter { (40...83).contains($0.pitch) }.map(loudness).sorted()
        let middle = (piano[(piano.count - 1) / 2] + piano[piano.count / 2]) / 2
        for region in try Instrument.guitar.load() {
            XCTAssertEqual(20 * log10(loudness(region) / middle), 0, accuracy: 1.5, "sample \(region.pitch)")
        }
    }

    /// Samples sent while notes sound (another instrument chosen): those notes ring on with theirs, the next take the new.
    func testTheNextNotesTakeNewSamplesAndTheNotesSoundingRingOn() {
        let rate = 48_000.0
        let steady = { (level: Float) in
            SampleRegion(pitch: 60, tuneCents: 0, data: [Float](repeating: level, count: Int(rate)), sampleRate: rate)
        }
        let engine = PlaybackEngine(sampleRate: rate)
        engine.handle(.samples([steady(0.5)]))
        engine.handle(.noteOn(pitch: 60, velocity: 127))
        let first = engine.render(frames: 256).last ?? 0
        engine.handle(.samples([steady(0.25)]))
        engine.handle(.noteOn(pitch: 62, velocity: 127))
        let both = engine.render(frames: 256).last ?? 0
        XCTAssertEqual(Double(both / first), 1.5, accuracy: 1e-3, "the first note at 0.5 and the next at 0.25")
    }

    /// The kit's piece opened and a player for it; `chosen`, when given, is set while the sound loads: after `load` has
    /// taken the piano and waits for music-core and the samples. The caller shuts the player down and closes the piece.
    private func openPlayer(choosing chosen: Instrument? = nil) async throws -> (player: Player, piece: Int32) {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        let player = Player()
        let loading = Task { await player.load(piece: piece.id) }
        if let chosen {
            // The test and `load` share the main actor: these yields let `load` start, take the instrument chosen then
            // (the piano) and wait on music-core, which takes far longer, before the choice comes.
            for _ in 0..<5 { await Task.yield() }
            player.instrument = chosen
        }
        await loading.value
        return (player, piece.id)
    }

    /// The guitar chosen while the piece plays round a loop: the guitar sounds, and the music plays on in its loop.
    func testTheGuitarChosenWhilePlayingSoundsAndThePieceLoopsOn() async throws {
        let (player, piece) = try await openPlayer()
        defer {
            player.shutdown()
            _ = MusicCore.close(piece: piece)
        }
        let loop = 0.0..<7680.0
        player.setLoop(loop)
        await until { player.state == .playing && player.tick > 480 }
        let before = player.sounding
        XCTAssertEqual(before, .piano, "the piano by default")

        player.instrument = .guitar
        await until { player.sounding == .guitar }
        let sounding = player.sounding
        let state = player.state
        let kept = player.loop
        let problem = player.problem
        XCTAssertEqual(sounding, .guitar)
        XCTAssertEqual(state, .playing, "plays on")
        XCTAssertEqual(kept, loop, "the loop kept")
        XCTAssertNil(problem, "the guitar's samples loaded")
    }

    /// The guitar chosen while the sound loads, after `load` took the piano: the guitar sounds once it has loaded.
    func testTheGuitarChosenWhileTheSoundLoadsSounds() async throws {
        let (player, piece) = try await openPlayer(choosing: .guitar)
        defer {
            player.shutdown()
            _ = MusicCore.close(piece: piece)
        }
        await until { player.sounding == .guitar }
        let sounding = player.sounding
        XCTAssertEqual(sounding, .guitar)
    }

    /// The guitar chosen and the piano again at once: the piano sounds, and the guitar read meanwhile never replaces it.
    func testTheLastChoiceSoundsWhenTheChoicesComeQuickly() async throws {
        let (player, piece) = try await openPlayer()
        defer {
            player.shutdown()
            _ = MusicCore.close(piece: piece)
        }
        player.instrument = .guitar
        // The guitar's samples start being read.
        await Task.yield()
        player.instrument = .piano
        try await Task.sleep(for: .seconds(1))
        let sounding = player.sounding
        let problem = player.problem
        XCTAssertEqual(sounding, .piano)
        XCTAssertNil(problem)
    }
}
