import Foundation

@testable import MotiffLab

/// What the scan server would answer for a sound, for the tests that send none: notes in milliseconds as a MIDI file.
enum HeardMidi {
    typealias Note = (key: UInt8, from: Int, to: Int)

    static func recording(_ notes: [Note], milliseconds: Int) -> HeardRecording {
        HeardRecording(engine: "test", milliseconds: Int64(milliseconds), parts: [(index: 0, midi: file(notes))])
    }

    /// One track of 500 ticks a quarter at 120 quarters a minute, so a tick is a millisecond.
    static func file(_ notes: [Note]) -> Data {
        var events: [(at: Int, bytes: [UInt8])] = []
        for note in notes {
            events.append((note.from, [0x90, note.key, 80]))
            events.append((note.to, [0x80, note.key, 0]))
        }
        var track: [UInt8] = [0, 0xFF, 0x51, 3, 0x07, 0xA1, 0x20]
        var now = 0
        for event in events.sorted(by: { ($0.at, $0.bytes[0]) < ($1.at, $1.bytes[0]) }) {
            track += length(event.at - now) + event.bytes
            now = event.at
        }
        track += [0, 0xFF, 0x2F, 0]
        let size = UInt32(track.count)
        return Data(Array("MThd".utf8) + [0, 0, 0, 6, 0, 0, 0, 1, 0x01, 0xF4] + Array("MTrk".utf8)
            + [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: size >> $0) } + track)
    }

    /// A MIDI file's variable length.
    private static func length(_ ticks: Int) -> [UInt8] {
        var (left, bytes) = (ticks >> 7, [UInt8(ticks & 0x7F)])
        while left > 0 {
            bytes.insert(UInt8(left & 0x7F) | 0x80, at: 0)
            left >>= 7
        }
        return bytes
    }
}
