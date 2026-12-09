import Foundation

/// «Сам» (v1.18 «Сначала сам», plan items 1, 3, 4 and 6): one lens of the stream, first among its chips while the door «Сам»
/// has closed the selection's notes (the workspace's `ClosedNotes`, the one owner of what is closed; the rows, which act
/// on it, are the workspace's `TryFirstRows`). It says one thing unasked, how to begin; it plays the selection whole,
/// slowly or a hand alone, the same calls as «Как сыграть»; it closes one hand where the hands can be told apart; it lists the hints as closed rows, each opened by a tap, from the lightest; and «Открыть
/// ноты», always there, opens the notes to check against, which passes the door (`DoorPath`). A hint music-core cannot
/// answer is not offered; one opened stays opened at that place on this iPad (`TryFirstMemory`), never counted.
enum TryFirst {
    /// The lens's id among the stream's (`InsightsController.lenses`, `show(lens:)`).
    static let lens = "tryFirst"
    static let contourFact = "tryFirst.contour"
    static let firstNotesFact = "tryFirst.firstNotes"
    static let keyFact = "tryFirst.key"
    static let chordsFact = "tryFirst.chords"
    /// Past this many bars the lens says, once and quietly, that a shorter stretch is easier (plan default 9).
    static let longBars = 8

    /// The hints, from the lightest to the strongest (plan item 4); the raw value is what this iPad keeps.
    enum Hint: String, CaseIterable, Sendable {
        case contour, rhythm, firstNote, key, chords, pieces, simpler, roll, right, left
    }

    /// The hint «Ритм» as music-core writes it (`InsightsController.rhythm`): the MEI the Reference's engraving lays out
    /// (`ReferenceNotation`) and the doubt of the notes it rests on.
    struct Rhythm: Equatable, Sendable {
        var mei: String
        var doubt: String?
    }

    static func fact(_ id: String, _ understanding: Understanding) -> Fact? {
        understanding.tryFirst.first { $0.id == id }
    }

    /// The hints music-core can answer here, in their order (E-self-3): a line, a key or chords it cannot name are left
    /// out; «Ритм» and «В ролле» always; «Из каких кусков» and «Сначала проще» as «Как сыграть» offers them; a hand's notes
    /// only where that hand is closed and the hands can be told apart (`closed`: the right's and the left's; nil where not).
    static func hints(_ understanding: Understanding, closed: (right: Bool, left: Bool)?) -> [Hint] {
        Hint.allCases.filter { hint in
            switch hint {
            case .contour: fact(contourFact, understanding) != nil
            case .rhythm, .roll: true
            case .firstNote: !(fact(firstNotesFact, understanding)?.places.isEmpty ?? true)
            case .key: fact(keyFact, understanding) != nil
            case .chords: fact(chordsFact, understanding) != nil
            case .pieces: HowToPlay.figures(understanding) != nil
            case .simpler: HowToPlay.simpler(understanding) != nil
            case .right: closed?.right == true
            case .left: closed?.left == true
            }
        }
    }

    /// A hint's name: «Из каких кусков» and «Сначала проще» as «Как сыграть» names its rows.
    static func title(_ hint: Hint, _ text: UIText) -> String {
        switch hint {
        case .pieces: text["howto.pieces"]
        case .simpler: text["howto.simpler"]
        default: text["self.hint.\(hint.rawValue)"]
        }
    }

    /// The fact a hint says in words; nil for one that only draws or sounds.
    static func words(_ hint: Hint, _ understanding: Understanding) -> Fact? {
        switch hint {
        case .contour: fact(contourFact, understanding)
        case .firstNote: fact(firstNotesFact, understanding)
        case .key: fact(keyFact, understanding)
        case .chords: fact(chordsFact, understanding)
        case .rhythm, .pieces, .simpler, .roll, .right, .left: nil
        }
    }
}
