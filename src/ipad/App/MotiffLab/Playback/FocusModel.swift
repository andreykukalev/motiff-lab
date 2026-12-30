import Foundation

/// What plays for the selection (ADR 0031 section 3, S3): the span Play and Loop take for it (#533 3), a version's notes to
/// hear, read for the version id the root hands in (S4b), and who the page-turn keys go to while the falling notes' window
/// is open. It reads the selection (SelectionModel) and owns nothing else; the views observe it.
@MainActor
final class FocusModel: ObservableObject {
    /// The span play takes for a selection, and the selection it was taken for.
    struct PlayRange: Equatable {
        var selection: ScoreSelection
        var range: Range<Double>
    }

    /// The selection read: what plays.
    private let selection: SelectionModel

    /// What Play and Loop take for the selection: its span (Lead-in went in v0.5.6, #533 3).
    @Published private(set) var playRange: PlayRange?
    /// The version's notes as music-core gives them to play (`playback` of `version`), for the version they are of.
    private var versionPlayback: (id: String, semitones: Int, notes: [PlaybackNote])?
    /// A page-turn key or pedal pressed while the falling notes' window is open (behavior.md, «Педаль и клавиатура», 4.2.3:
    /// there the pedal goes to the next and the previous place), told +1 or -1 to who owns the places' arrows (the piece's
    /// session); nil where none does, and the keys turn the pages.
    var placeKeys: (@MainActor (Int) -> Void)?

    init(selection: SelectionModel) {
        self.selection = selection
    }

    /// The notes of the version (`id`) in the piece in the score's time, moved `semitones` from the written ones as the
    /// pages are (v1.10), as music-core gives them to play, kept until the notes change (`forgetVersionNotes`); nil when
    /// another version's were read meanwhile.
    func versionNotes(of id: String, in piece: Int32, moved semitones: Int) async -> [PlaybackNote]? {
        if versionPlayback?.id != id || versionPlayback?.semitones != semitones {
            let request = facadeRequest(KeyChoice.fields(["of": "version", "id": id], moved: semitones))
            let answer = await PieceCore(piece: piece).playback(request)
            versionPlayback = (id, semitones, answer.value.map(PlaybackScore.init)?.notes ?? [])
        }
        return versionPlayback?.id == id && versionPlayback?.semitones == semitones ? versionPlayback?.notes : nil
    }

    /// The notes changed, or another piece is shown: a version's notes are read again when next heard.
    func forgetVersionNotes() {
        versionPlayback = nil
    }

    /// What play takes for the selection now: its span; none without a selection.
    func updatePlayRange() {
        guard let selected = selection.selection else {
            playRange = nil
            return
        }
        playRange = PlayRange(selection: selected, range: selected.onset..<selected.end)
    }

    /// A page-turn key or pedal pressed with the window open: forward (1) or back (-1), told to `placeKeys`.
    func placeKey(_ by: Int) {
        placeKeys?(by)
    }
}
