import Foundation

/// The recording the walk opens as a piece of its own (Walk.Start.recording, `-ml-screens-recording`): a WAV file made
/// here, as ScreensPdf makes the PDF, so the walk needs no microphone and no player's recording goes into the repository.
enum ScreensRecording {
    /// Für Elise's first bars as plain tones, each fading as a struck string does: a mono 16-bit WAV of about eight seconds
    /// whose waveform shows the notes one by one.
    static func write(name: String = "Elise-recording.wav") -> URL? {
        let rate = 22_050
        // The opening's pitches (MIDI) and lengths in eighths, at 72 dotted quarters a minute.
        let notes: [(pitch: Double, eighths: Int)] = [
            (76, 1), (75, 1), (76, 1), (75, 1), (76, 1), (71, 1), (74, 1), (72, 1), (69, 3),
            (60, 1), (64, 1), (69, 1), (71, 3), (64, 1), (68, 1), (71, 1), (72, 3),
        ]
        let eighth = 60.0 / 72 / 3
        var samples: [Int16] = []
        for note in notes {
            let frequency = 440 * pow(2, (note.pitch - 69) / 12)
            let count = Int(Double(rate) * eighth * Double(note.eighths))
            for index in 0..<count {
                let time = Double(index) / Double(rate)
                let level = 0.6 * exp(-3 * time)
                samples.append(Int16(level * sin(2 * .pi * frequency * time) * Double(Int16.max)))
            }
        }
        var data = Data()
        func append<Value: FixedWidthInteger>(_ value: Value) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = samples.count * 2
        data.append(contentsOf: Array("RIFF".utf8))
        append(UInt32(36 + bytes))
        data.append(contentsOf: Array("WAVEfmt ".utf8))
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(1))
        append(UInt32(rate))
        append(UInt32(rate * 2))
        append(UInt16(2))
        append(UInt16(16))
        data.append(contentsOf: Array("data".utf8))
        append(UInt32(bytes))
        samples.forEach { append($0) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            print("SCREEN-WRITE \(url.path): \(error)")
            return nil
        }
    }
}
