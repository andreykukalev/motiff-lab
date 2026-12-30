/// A note a machine heard in a recording: heard, never known to be there, so whatever shows it says so (CLAUDE.md,
/// «Conventions»). Its moments are whole milliseconds of the recording, as `RecordingSegment` counts them.
struct HeardNote: Equatable, Sendable {
    /// The key as MIDI numbers it, 21 (the lowest A) to 108.
    let key: Int
    let start: Int
    let end: Int
    /// How hard the key was struck, 1 to 127, as the machine judges it.
    let velocity: Int
}

/// A note as one window of the recording has it (`HearingWindows`): one that sounds over the window's edge is cut there.
struct HeardSpan: Equatable, Sendable {
    let note: HeardNote
    /// Whether the note was struck in the window; else it sounded already as the window began.
    let begins: Bool
    /// Whether the note ended in the window; else it still sounded as the window ended.
    let ends: Bool
}
