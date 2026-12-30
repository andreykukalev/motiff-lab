import XCTest

@testable import MotiffLab

/// What makes a recording easier to hear (canvas ZV-16, ZV-17), as numbers: the balance, the bass an octave up and the tuning measured.
final class RecordingShapingTests: XCTestCase {
    private let rate = 48_000.0

    private func sound(_ tones: [(hertz: Double, loud: Double)], seconds: Double = 2) -> [Float] {
        (0..<Int(rate * seconds)).map { frame in
            Float(tones.reduce(0) { $0 + $1.loud * sin(2 * .pi * $1.hertz * Double(frame) / rate) })
        }
    }

    /// How loud a tone is in the last second of the sound.
    private func loud(_ hertz: Double, in sound: [Float]) -> Double {
        let last = sound.suffix(Int(rate))
        var (across, up) = (0.0, 0.0)
        for (frame, sample) in last.enumerated() {
            let turn = 2 * .pi * hertz * Double(frame) / rate
            let hann = 0.5 - 0.5 * cos(2 * .pi * Double(frame) / rate)
            across += Double(sample) * hann * cos(turn)
            up += Double(sample) * hann * sin(turn)
        }
        return 4 * (across * across + up * up).squareRoot() / rate
    }

    private func moved(_ sound: [Float], on: Bool = true) -> [Float] {
        let asked = BassOctaveSwitch()
        asked.on = on
        let bass = BassOctave(rate: rate, channels: 1, asked: asked)
        var moved = sound
        moved.withUnsafeMutableBufferPointer { samples in
            for start in stride(from: 0, to: samples.count, by: 512) {
                withUnsafePointer(to: Optional(samples.baseAddress! + start)) {
                    bass.run(UnsafeBufferPointer(start: $0, count: 1), frames: min(512, samples.count - start))
                }
            }
        }
        return moved
    }

    func testALowNoteSoundsAnOctaveHigherAndTheMelodyStays() {
        let bass = moved(sound([(55, 0.3), (110, 0.2)]))
        XCTAssertEqual(loud(110, in: bass), 0.3, accuracy: 0.03)
        XCTAssertEqual(loud(220, in: bass), 0.2, accuracy: 0.03)
        XCTAssertLessThan(loud(55, in: bass), 0.01)
        let melody = moved(sound([(880, 0.3)]))
        XCTAssertEqual(loud(880, in: melody), 0.3, accuracy: 0.01)
        XCTAssertLessThan(loud(1_760, in: melody), 0.001)
    }

    func testTwoLowNotesTogetherAreBothMovedWithLittleBetweenThem() {
        let bass = moved(sound([(65.4, 0.3), (98, 0.3)]))
        XCTAssertGreaterThan(loud(130.8, in: bass), 0.2)
        XCTAssertGreaterThan(loud(196, in: bass), 0.2)
        XCTAssertLessThan(loud(163.4, in: bass), 0.02)
    }

    func testOffTheSoundIsUntouched() {
        let tones = sound([(55, 0.3), (440, 0.2)], seconds: 0.2)
        XCTAssertEqual(moved(tones, on: false), tones)
    }

    /// E-receq-1: one side only gets quieter, never the other louder.
    func testTheBalanceOnlyMakesTheOtherSideQuieter() {
        XCTAssertEqual([RecordingTone(0).low, RecordingTone(0).high], [0, 0])
        XCTAssertEqual([RecordingTone(-100).low, RecordingTone(-100).high], [0, -24])
        XCTAssertEqual([RecordingTone(50).low, RecordingTone(50).high], [-12, 0])
        XCTAssertEqual(RecordingTone(-300).value, -100)
    }

    /// A chord of a piano `cents` off, each note with its overtones.
    private func chord(_ keys: [Int], cents: Double) -> [Float] {
        let rate = Double(RecordingTuning.rate)
        let tones = keys.flatMap { (key: Int) -> [(Double, Double)] in
            let octaves: Double = (Double(key - 69) + cents / 100) / 12
            let hertz: Double = 440 * pow(2.0, octaves)
            return (1...6).map { (part: Int) -> (Double, Double) in (hertz * Double(part), 0.1 / Double(part)) }
        }
        return (0..<RecordingTuning.width).map { frame in
            let time = Double(frame) / rate
            return Float(tones.reduce(0.0) { (sum: Double, tone: (Double, Double)) -> Double in
                let turn: Double = 2 * Double.pi * tone.0 * time + tone.0
                return sum + tone.1 * sin(turn)
            })
        }
    }

    func testTheTuningIsMeasuredWhereTheTonesAgreeAndNotSaidWhereTheyDoNot() throws {
        let chords = [[45, 57, 61, 64], [48, 60, 64, 67], [50, 57, 62, 65]]
        for cents in [-45.0, -20, 0, 30] {
            let measured = try XCTUnwrap(RecordingTuning.cents(of: chords.flatMap { RecordingTuning.tones(in: chord($0, cents: cents)) }))
            XCTAssertEqual(Double(measured), cents, accuracy: 4)
        }
        let gliding = [-40.0, 30, 10, -20, 45, 0, 20, -35].enumerated().flatMap { RecordingTuning.tones(in: chord([57 + $0], cents: $1)) }
        XCTAssertNil(RecordingTuning.cents(of: gliding))
        XCTAssertNil(RecordingTuning.cents(of: RecordingTuning.tones(in: [Float](repeating: 0, count: RecordingTuning.width))), "silence says nothing")
    }
}
