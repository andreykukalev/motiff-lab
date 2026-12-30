/// Which hands sound (#328): both, or one alone, as music-core gives that hand's
/// notes (`playback` with "hands"). The hands are the ones the notes carry, read from the file or inferred by music-core;
/// the app never works out a hand itself.
enum PlayerHands: String, CaseIterable, Sendable {
    case both, right, left
}
