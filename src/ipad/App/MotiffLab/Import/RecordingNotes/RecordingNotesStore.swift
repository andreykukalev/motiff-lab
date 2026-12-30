import Foundation

/// The notes heard in a recording, kept on this iPad between openings: hearing a minute takes seconds of the iPad's
/// work. One file for a sound in the app's Caches, which iPadOS may empty: the recording is then heard again. A line of
/// JSON for what the notes were heard in, then one for each window as it is heard, so an app closed midway loses none of
/// the windows before. The notes as the engine gave them, before the windows are joined (`HearingWindows`).
struct RecordingNotesStore: Sendable {
    static var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("RecordingNotes", isDirectory: true)
    }

    let file: URL
    /// The file's first line, for the sound as its file was when this was made: notes heard while the sound was replaced are
    /// never taken for the new one's. nil when the sound's file could not be seen; nothing is kept then.
    private let head: Head?

    /// `engine`: what hears (`RecordingNotesSource.engine`); what another heard is not used.
    init(sound: URL, engine: String, folder: URL) {
        file = folder.appendingPathComponent(SoundStamp.name(of: sound)).appendingPathExtension("notes")
        let windows = [HearingWindows.length, HearingWindows.step, HearingWindows.lead]
        head = SoundStamp(of: sound).map { Head(engine: engine, windows: windows, sound: $0) }
    }

    /// A window heard: what was heard and the seconds it took, by which the iPad's pace is known.
    struct Window: Equatable, Sendable {
        let spans: [HeardSpan]
        let seconds: Double
    }

    /// The windows kept for the sound; none when it is another sound's or another engine's. A line cut
    /// short or damaged is a window not heard.
    func windows() -> [Int: Window] {
        guard let data = try? Data(contentsOf: file) else { return [:] }
        let lines = data.split(separator: Self.newline)
        guard let head, let first = lines.first, Self.read(Head.self, first) == head else { return [:] }
        return lines.dropFirst().compactMap { Self.read(Line.self, $0) }.reduce(into: [:]) { windows, line in
            let spans = line.notes.compactMap(Self.span)
            if spans.count == line.notes.count { windows[line.window] = Window(spans: spans, seconds: line.seconds) }
        }
    }

    /// Keeps one more window, after those kept for the same sound and engine or in place of others'. A folder that cannot be
    /// written keeps nothing, and the window is heard again next time.
    func keep(_ window: Window, at index: Int) {
        guard let head, let line = Self.line(Line(window: index, seconds: window.seconds, notes: window.spans.map(Self.numbers))) else { return }
        if let kept = try? FileHandle(forUpdating: file) {
            defer { try? kept.close() }
            let first = (try? kept.read(upToCount: 1_024))?.split(separator: Self.newline).first
            if first.flatMap({ Self.read(Head.self, $0) }) == head {
                _ = try? kept.seekToEnd()
                try? kept.write(contentsOf: line)
                return
            }
        }
        guard let opening = Self.line(head) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? (opening + line).write(to: file, options: .atomic)
    }

    private struct Head: Codable, Equatable {
        let engine: String
        /// How the recording was cut: windows cut in another way say nothing of these.
        let windows: [Int]
        let sound: SoundStamp
    }

    private struct Line: Codable {
        let window: Int
        let seconds: Double
        let notes: [[Int]]
    }

    private static let newline = UInt8(ascii: "\n")

    /// A line of the file, on a line of its own also after one cut short.
    private static func line(_ value: some Encodable) -> Data? {
        (try? JSONEncoder().encode(value)).map { [newline] + $0 + [newline] }
    }

    private static func read<Value: Decodable>(_ type: Value.Type, _ line: Data) -> Value? {
        try? JSONDecoder().decode(type, from: line)
    }

    private static func numbers(_ span: HeardSpan) -> [Int] {
        [span.note.key, span.note.start, span.note.end, span.note.velocity, span.begins ? 1 : 0, span.ends ? 1 : 0]
    }

    private static func span(_ numbers: [Int]) -> HeardSpan? {
        guard numbers.count == 6 else { return nil }
        let note = HeardNote(key: numbers[0], start: numbers[1], end: numbers[2], velocity: numbers[3])
        return HeardSpan(note: note, begins: numbers[4] == 1, ends: numbers[5] == 1)
    }
}
