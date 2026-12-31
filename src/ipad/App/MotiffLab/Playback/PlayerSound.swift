import Foundation

/// What of the piece the player sounds, as the musician chose it, and the `playback` request music-core answers it by.
/// One value the player holds (`Player.sound`): a change of any part of it applies at once, also while playing, and the
/// loop and the place stay.
struct PlayerSound: Equatable {
    /// Which hands sound (#328): the piece's notes as music-core gives them for both hands or for one alone.
    var hands = PlayerHands.both
    /// Only the rhythm sounds (2.0 stage 3, «Ритм без высоты», `playback` "of": "rhythm"): each hand on one pitch.
    var rhythm = false
    /// «Аккорды по кругу» (2.0 stage 3, brief 4.4.15, `playback` "of": "chords"): the stretch whose chords sound in
    /// place of the piece's notes, the melody silent; nil for the piece's own notes.
    var chords: Range<Double>?
    /// What of «Сыграть сразу» sounds in place of the piece's notes and of the hands chosen; nil for none.
    var now: PlayNowSound?
    /// The guitar version sounding in place of the piece's notes while the guitar view shows it (v1.9 и-1, `playback` "of":
    /// "guitar"), nil for the piece's own; its voices apply, not the hands.
    var guitar: GuitarPlay?
    /// The semitones the notes sound from the written ones (v1.10, `KeyViewModel.shown`).
    var semitones = 0
    /// Which of the guitar version's lines sounds (the pill's «Голоса»).
    var voices = GuitarVoices.all
    /// What is written sounds, whatever try stands in the piece in its place (`drafts.standing`): what is compared with it or found in it.
    var written = false

    /// The same key within the octave `playback` can move the notes by.
    static func withinAnOctave(_ semitones: Int) -> Int {
        abs(semitones) > 12 ? semitones % 12 : semitones
    }

    /// Whether the piece sounds whole, as written or in the key shown: both hands, their pitches, no chords' round, no
    /// guitar version. An equality with the sound a piece starts with, so any part this type gets later is left out by
    /// itself. Only what is heard so is the musician listening to the place (the work's trace, brief 4.3.16; review
    /// of #1085: one hand alone is not a full listen).
    var whole: Bool { self == PlayerSound(semitones: semitones) }

    /// The `playback` request for it: the guitar version and the voices heard at its level (v1.9 и-1), else what of «Сыграть сразу» sounds, else the chords
    /// of the stretch, which no hand is asked of, else the hands chosen (nothing for both, as before); each `semitones`
    /// from the written notes (the key shown, v1.10). With `rhythm` the hands chosen sound as their rhythm alone ("of":
    /// "rhythm"); a guitar version and the chords' round sound as themselves.
    var request: String? {
        if let guitar {
            return facadeRequest(KeyChoice.fields(guitar.fields.merging(["of": "guitar", "voice": voices.heard(at: guitar.level).rawValue]) { _, new in new }, moved: semitones))
        }
        if let now { return facadeRequest(KeyChoice.fields(now.fields, moved: semitones)) }
        if let chords {
            return facadeRequest(KeyChoice.fields(["of": "chords", "span": ChordRoundAnswer.span(chords)], moved: semitones))
        }
        guard semitones != 0 || rhythm || written else { return Player.handsRequest(hands) }
        var fields: [String: Any] = hands == .both ? [:] : ["hands": hands.rawValue]
        if rhythm { fields["of"] = "rhythm" }
        if written { fields["written"] = true }
        return facadeRequest(KeyChoice.fields(fields, moved: semitones))
    }
}
