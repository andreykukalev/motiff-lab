/// Why the recording does not sound (RecordingPlayer), for the interface to word.
enum RecordingFailure: Equatable, Sendable {
    /// The file has no sound this iPad reads: gone, damaged, protected, or of more than two channels.
    case unreadable
    /// The iPad's audio did not start.
    case noSound
}

/// Why the recording's sound stopped when the musician did not stop it.
enum RecordingHalt: Equatable, Sendable {
    /// A call, another app's sound, the background or the headphones gone paused it where it was (brief 6.6).
    case interrupted
    /// What played, the segment or the recording, was heard to its end with «Цикл» off (E-recloop-10).
    case ended
}
