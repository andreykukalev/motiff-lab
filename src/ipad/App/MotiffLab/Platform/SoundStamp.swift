import Foundation

/// A sound's file as it is now, for what is worked out from the sound and kept in the app's Caches (its levels, its
/// notes): another size or date is another sound, such as a recording linked again, and what was kept is not its.
struct SoundStamp: Codable, Equatable, Sendable {
    let bytes: Int64
    /// The file's date in milliseconds.
    let modified: Int64

    /// nil when the sound's file cannot be seen. Asked of the file itself each time: a `URL` answers with the size and
    /// date it read first, also after the file was replaced.
    init?(of sound: URL) {
        guard let file = try? FileManager.default.attributesOfItem(atPath: sound.path),
              let bytes = file[.size] as? NSNumber, let modified = file[.modificationDate] as? Date else { return nil }
        self.bytes = bytes.int64Value
        self.modified = Int64((modified.timeIntervalSince1970 * 1000).rounded())
    }

    /// A name for what is kept of a sound: its folder and file (a project and its original, `OriginalSounds`), then `more`.
    static func name(of sound: URL, _ more: String...) -> String {
        ([sound.deletingLastPathComponent().lastPathComponent, sound.lastPathComponent] + more).map(OriginalSounds.safe).joined(separator: "-")
    }
}
