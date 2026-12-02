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

    /// The guitar chosen while the piece plays round a loop, then the piano again: the music plays on in its loop, and the
    /// guitar's samples load without a problem.
    func testAnInstrumentChosenWhilePlayingPlaysOnInTheLoop() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        let player = Player()
        defer {
            player.shutdown()
            _ = MusicCore.close(piece: piece.id)
        }
        await player.load(piece: piece.id)
        let loop = 0.0..<7680.0
        player.setLoop(loop)
        await until { player.state == .playing && player.tick > 480 }

        for instrument in [Instrument.guitar, .piano] {
            player.instrument = instrument
            try await Task.sleep(for: .milliseconds(500))
            let state = player.state
            let kept = player.loop
            let problem = player.problem
            XCTAssertEqual(state, .playing, "\(instrument): plays on")
            XCTAssertEqual(kept, loop, "\(instrument): the loop kept")
            XCTAssertNil(problem, "\(instrument): its samples loaded")
        }
    }
}
