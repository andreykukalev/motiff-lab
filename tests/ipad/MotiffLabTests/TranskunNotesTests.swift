import XCTest

@testable import MotiffLab

/// The arithmetic around the network that hears a recording (1.34, #1453): the spectrum it takes, the notes laid from its
/// scores and their touch. The numbers it is held to are those of the Python package transkun 2.0.1 (tools/transkun).
final class TranskunNotesTests: XCTestCase {
    /// The package's numbers for `sound`, by frame, band and shape.
    private static let spectrum: [([Int], Float)] = [
        ([0, 40, 0], 1.41317), ([0, 3, 5], 0.50951), ([100, 40, 0], 1.50893), ([100, 40, 3], 1.54991), ([195, 150, 0], 0.62872),
        ([195, 228, 1], 0.36889), ([196, 40, 4], 1.48422), ([344, 101, 2], 0.97282), ([400, 101, 0], 1.33586), ([400, 101, 5], 1.27255),
        ([400, 42, 1], 1.32264), ([690, 40, 2], 1.12747), ([690, 0, 0], 0.68964),
    ]

    /// Two tones and a click, the same as the package was given.
    private var sound: [Float] {
        (0..<TranskunSpectrum.samples).map { sample in
            let time = Double(sample) / Double(TranskunSpectrum.rate)
            let tones = 0.3 * sin(2 * Double.pi * 440 * time) + (time > 8 ? 0.1 * sin(2 * Double.pi * 1_500 * time) : 0)
            return Float(tones) + (sample == 200_000 ? 0.9 : 0)
        }
    }

    func testTheSpectrumIsThePackages() {
        let input = TranskunSpectrum().input(sound)
        XCTAssertEqual(input.count, 691 * 229 * 6)
        for (place, value) in Self.spectrum {
            let index = (place[0] * TranskunSpectrum.bands + place[1]) * TranskunSpectrum.shapes + place[2]
            XCTAssertEqual(input[index], value, accuracy: 0.002, "frame \(place[0]), band \(place[1]), shape \(place[2])")
        }
    }

    func testSilenceIsNothingOnTheNetworksScale() {
        let input = TranskunSpectrum().input([Float](repeating: 0, count: TranskunSpectrum.samples))
        XCTAssertEqual(input.map(abs).max() ?? 1, 0, accuracy: 1e-5)
        XCTAssertEqual(TranskunSpectrum().input([]).count, input.count, "a sound shorter than the window ends in silence")
    }

    /// The best notes one after another, against every way to lay them, on small tables of scores.
    func testThePathIsTheBestOfAll() {
        var random = SystemRandomNumberGenerator()
        for _ in 0..<200 {
            let frames = Int.random(in: 1...6, using: &random)
            let longer = (0..<frames * frames).map { _ in Float.random(in: -1...1, using: &random) }
            let alone = (0..<frames).map { _ in Float.random(in: -1...1, using: &random) }
            func score(_ note: ClosedRange<Int>) -> Float {
                note.count == 1 ? alone[note.lowerBound] : longer[note.lowerBound * frames + note.upperBound] * Float(note.count - 1)
            }
            func best(from frame: Int) -> Float {
                guard frame < frames else { return 0 }
                let after = ((frame + 1)..<max(frame + 1, frames)).map { score(frame...$0) + best(from: $0) }
                return max(0, alone[frame]) + max(best(from: frame + 1), after.max() ?? -.infinity)
            }
            let notes = TranskunPath.best(longer, alone: alone)
            XCTAssertEqual(notes.map(score).reduce(0, +), best(from: 0), accuracy: 1e-4, "\(longer) \(alone)")
            for (note, next) in zip(notes, notes.dropFirst()) { XCTAssertLessThanOrEqual(note.upperBound, next.lowerBound) }
        }
    }

    /// A row holds how the frame ends a note, how it begins one, and a note within it alone.
    func testANoteIsFoundByWhereItBeginsAndEnds() {
        let frames = 12
        var scores = [Float](repeating: -1, count: frames * TranskunPath.row)
        for frame in 0..<frames {
            for place in 0..<2 * TranskunPath.half { scores[frame * TranskunPath.row + place] = 0 }
        }
        scores[7 * TranskunPath.row + 3] = 4
        scores[2 * TranskunPath.row + TranskunPath.half + 3] = 4
        scores[9 * TranskunPath.row + 2 * TranskunPath.half] = 1
        XCTAssertEqual(TranskunPath.notes(scores), [2...7, 9...9])
        XCTAssertEqual(TranskunPath.notes([]), [])
    }

    func testTheMomentAScoreStandsFor() {
        XCTAssertEqual(TranskunTouch.offset(0), 0, accuracy: 1e-9)
        XCTAssertEqual(TranskunTouch.offset(2), 0.158_099, accuracy: 1e-5)
        XCTAssertEqual(TranskunTouch.offset(-2), -0.158_099, accuracy: 1e-5)
        XCTAssertEqual(TranskunTouch.offset(0.001), TranskunTouch.offset(0.000_999), accuracy: 1e-6, "no step where the formula changes")
        XCTAssertEqual(TranskunTouch.offset(1_000), 0.5)
        XCTAssertEqual(TranskunTouch.offset(-1_000), -0.5)
    }

    func testTheNotesOfAKeyAsSpans() {
        func touch(_ velocity: Int, _ edges: [Float]) -> TranskunTouch {
            let scores = (0..<TranskunTouch.velocities).map { Float($0 == velocity ? 1 : 0) }
            return TranskunTouch(velocity: scores[...], edges: edges[...])
        }
        let notes = [
            (frames: 0...10, touch: touch(70, [-1_000, 1_000, -1, -1])),
            (frames: 10...20, touch: touch(50, [0, 0, -1, -1])),
            (frames: 600...689, touch: touch(30, [0, 0, 1, -1])),
        ]
        let spans = TranskunTouch.spans(60, notes, from: -2_000)
        XCTAssertEqual(spans.map(\.note.velocity), [70, 50, 30])
        XCTAssertEqual(spans.map(\.begins), [false, true, true], "a note at the window's first frame may have been struck before it")
        XCTAssertEqual(spans.map(\.ends), [true, true, false], "and one at the last may sound on")
        XCTAssertEqual(spans.map(\.note.start), [0, 0, 11_932], "nothing is before the recording's start")
        let later = TranskunTouch.spans(60, notes, from: 11_000).map(\.note)
        XCTAssertEqual(later.map(\.start), [11_000, 11_244, 24_932])
        XCTAssertEqual(later.map(\.end), [11_244, 11_464, 26_999], "a key's notes do not overlap")
    }
}
