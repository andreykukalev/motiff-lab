import Foundation

/// A recording's levels kept on this iPad between openings (2.0 stage 2): reading them takes the whole sound, seconds
/// for a long recording, and the recording's screen opens within its budget (docs/performance.md). One small file for a
/// sound and a window in the app's Caches, which iPadOS may empty: the levels are then read again. Never beside the sound
/// itself, where `OriginalSounds.file(project:original:)` finds a sound by listing its folder. Only the keeping: what
/// the levels are is `RecordingSound`'s, what is drawn of them `RecordingWave`'s.
enum RecordingLevelsCache {
    static var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("RecordingLevels", isDirectory: true)
    }

    /// The file's first number: these levels' layout, four 64-bit numbers (this one, the window, the sound's size and its
    /// date) and then each level in 16 bits, all little-endian.
    private static let layout: Int64 = 0x4D4C_5756_0000_0001
    private static let headBytes = 4 * MemoryLayout<Int64>.size

    /// The levels kept for the sound at `url` read every `window` milliseconds; nil when none are kept, or the sound's
    /// file is no longer the one they were read from (another size or date: the recording was linked again).
    static func levels(of sound: URL, every window: Int, in folder: URL) -> [Int]? {
        guard let head = head(of: sound, every: window), let data = try? Data(contentsOf: file(for: sound, every: window, in: folder)),
              data.count > headBytes, (data.count - headBytes) % MemoryLayout<UInt16>.size == 0 else { return nil }
        let kept = data.withUnsafeBytes { raw in
            (0..<head.count).map { Int64(littleEndian: raw.loadUnaligned(fromByteOffset: $0 * MemoryLayout<Int64>.size, as: Int64.self)) }
        }
        guard kept == head else { return nil }
        return data.dropFirst(headBytes).withUnsafeBytes { raw in
            (0..<raw.count / MemoryLayout<UInt16>.size).map {
                Int(UInt16(littleEndian: raw.loadUnaligned(fromByteOffset: $0 * MemoryLayout<UInt16>.size, as: UInt16.self)))
            }
        }
    }

    /// Keeps the levels read from the sound at `url` every `window` milliseconds, in place of those kept before; a
    /// folder that cannot be written keeps nothing, and the levels are read again next time.
    static func keep(_ levels: [Int], of sound: URL, every window: Int, in folder: URL) {
        guard let head = head(of: sound, every: window) else { return }
        var data = Data(capacity: headBytes + levels.count * MemoryLayout<UInt16>.size)
        for number in head { withUnsafeBytes(of: number.littleEndian) { data.append(contentsOf: $0) } }
        for level in levels { withUnsafeBytes(of: UInt16(clamping: level).littleEndian) { data.append(contentsOf: $0) } }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: file(for: sound, every: window, in: folder), options: .atomic)
    }

    /// Named by the sound's folder and file (a project and its original, `OriginalSounds`) and the window.
    private static func file(for sound: URL, every window: Int, in folder: URL) -> URL {
        let name = [sound.deletingLastPathComponent().lastPathComponent, sound.lastPathComponent, String(window)].map(OriginalSounds.safe)
        return folder.appendingPathComponent(name.joined(separator: "-")).appendingPathExtension("levels")
    }

    /// What the kept file opens with for this sound as it is now; nil when the sound's file cannot be seen. Asked of the
    /// file itself each time: a `URL` answers with the size and date it read first, also after the file was replaced.
    private static func head(of sound: URL, every window: Int) -> [Int64]? {
        guard let file = try? FileManager.default.attributesOfItem(atPath: sound.path),
              let bytes = file[.size] as? NSNumber, let modified = file[.modificationDate] as? Date else { return nil }
        return [layout, Int64(window), bytes.int64Value, Int64((modified.timeIntervalSince1970 * 1000).rounded())]
    }
}
