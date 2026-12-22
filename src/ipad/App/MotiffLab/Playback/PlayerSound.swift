import Foundation

/// What of the piece the player sounds, as the musician chose it, and the `playback` request music-core answers it by.
/// One value the player holds (`Player.sound`): a change of any part of it applies at once, also while playing, and the
/// loop and the place stay.
struct PlayerSound: Equatable {
    /// Which hands sound (#328): the piece's notes as music-core gives them for both hands or for one alone.
    var hands = PlayerHands.both
    /// «Аккорды по кругу» (2.0 stage 3, brief 4.4.15, `playback` "of": "chords"): the stretch whose chords sound in
    /// place of the piece's notes, the melody silent; nil for the piece's own notes.
    var chords: Range<Double>?
    /// The guitar version sounding in place of the piece's notes while the guitar view shows it (v1.9 и-1, `playback` "of":
    /// "guitar"), nil for the piece's own; its voices apply, not the hands.
    var guitar: GuitarPlay?
    /// The semitones the notes sound from the written ones (v1.10, `KeyViewModel.shown`).
    var semitones = 0
    /// Which of the guitar version's lines sounds (the pill's «Голоса»).
    var voices = GuitarVoices.all

    /// The `playback` request for it: the guitar version and the voices heard at its level (v1.9 и-1), else the chords
    /// of the stretch, which no hand is asked of, else the hands chosen (nothing for both, as before); each `semitones`
    /// from the written notes (the key shown, v1.10).
    var request: String? {
        if let guitar {
            return facadeRequest(KeyChoice.fields(guitar.fields.merging(["of": "guitar", "voice": voices.heard(at: guitar.level).rawValue]) { _, new in new }, moved: semitones))
        }
        if let chords {
            return facadeRequest(KeyChoice.fields(["of": "chords", "span": ChordRoundAnswer.span(chords)], moved: semitones))
        }
        guard semitones != 0 else { return Player.handsRequest(hands) }
        return facadeRequest(KeyChoice.fields(hands == .both ? [:] : ["hands": hands.rawValue], moved: semitones))
    }
}
