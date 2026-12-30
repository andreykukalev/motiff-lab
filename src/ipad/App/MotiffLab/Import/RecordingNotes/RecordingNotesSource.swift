import Foundation

/// What hears the notes of a recording, one window at a time (`HearingWindows`). `RecordingNotes` asks it and nothing
/// else does, so another source, such as the scan server, takes its place with no change to what shows the notes.
protocol RecordingNotesSource: Sendable {
    /// The engine and its version: notes another engine heard are not used, the recording is heard again.
    var engine: String { get }
    /// Takes into memory what hearing needs, before the first window.
    func prepare() async throws
    /// The notes of the window of the sound at `url`, which may begin before the recording and end after it. The spans of
    /// a key are in time order and do not overlap.
    func hear(_ window: Range<Int>, of url: URL) async throws -> [HeardSpan]
    /// Lets go of what `prepare` took.
    func rest() async
}

/// The source the app hears recordings with.
enum RecordingNotesSources {
    /// Transkun on the iPad itself, free and with no network. nil here takes the model out of use: no recording is heard.
    /// Before a public or paid release Andrei decides whether its weights may stay (tools/transkun/README.md).
    static func current() -> (any RecordingNotesSource)? { TranskunSource() }
}
