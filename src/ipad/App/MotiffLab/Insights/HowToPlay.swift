import Foundation

/// «Как сыграть» (v1.15 plan item 2, v1.16 items 1–3): one lens of the stream, first among its chips, whose rows are built
/// only from what music-core already returns for the selection and the screen's own ways to play it: what each hand plays
/// («Из каких кусков»), where the passage is heard again (less to learn than it seems), the hands with the texture, where
/// the work is («Где трудно»), the fingering, the loop speeding up, Focus with the roll, music-core's «Упростить» first,
/// then as written, and the signs drawn in those bars. No row says anything music-core does not state.
enum HowToPlay {
    /// The lens's id among the stream's (`InsightsController.lenses`, `show(lens:)`).
    static let lens = "howToPlay"
    static let recurrencesFact = "structure.recurrences"
    static let textureFact = "character.texture"
    /// What each hand plays, a place a line (music-core's `HandFigures`, v1.16).
    static let figuresFact = "character.figures"
    /// The selection's places of work, or the line that it has none (music-core's `PieceWork.SelectionFact`, v1.16).
    static let workFact = "character.work"
    /// The signs «Как читать эти знаки» lists before «Ещё N».
    static let signsShown = 6
    /// The Try chip «Упростить» (`TryChips`), offered on a fact where its step runs on the selection.
    static let simplifyChip = "v6.simplify"

    /// What the screen does for a row, built by Workspace, which holds the player and the score; nil where it is not
    /// offered.
    struct Actions {
        /// «Правая», «Левая»: the selection looped in that hand alone (`true` for the right); nil where the hands cannot be
        /// told apart.
        var hear: ((_ right: Bool) -> Void)?
        /// «Аппликатура» for the selection's notes; nil on a guitar version, whose fingers are the guitar's.
        var fingering: (() -> Void)?
        /// The notes are shown as a guitar version: no row about the piano's hands or the piano score's signs (as
        /// `DnaScreen.guitar`).
        var guitar: Bool
        /// The loop speeding up (v1.13's ramp), with its numbers in words.
        var slowly: (words: String, start: () -> Void)?
        /// «Медленно здесь»: a place of «Где трудно» selected and looped speeding up, as the map's «Медленно».
        var slowlyAt: ((Range<Double>) -> Void)?
        /// Focus with the roll: where the notes lie on the keyboard.
        var keyboard: (() -> Void)?
    }

    /// Where music-core hears the selection again in the piece, a place each time; nil where it names none.
    static func recurrences(_ understanding: Understanding) -> Fact? {
        understanding.facts.first { $0.id == recurrencesFact && !$0.places.isEmpty }
    }

    /// The texture, which says what each hand plays; nil where music-core states none.
    static func texture(_ understanding: Understanding) -> Fact? {
        understanding.facts.first { $0.id == textureFact }
    }

    /// What each hand plays, a place a line; nil where music-core names no figure.
    static func figures(_ understanding: Understanding) -> Fact? {
        understanding.facts.first { $0.id == figuresFact && !$0.places.isEmpty }
    }

    /// Where the work is, a place each (at most three), or music-core's line that there is none; nil where it states
    /// neither (a piece with no tempo).
    static func work(_ understanding: Understanding) -> Fact? {
        understanding.facts.first { $0.id == workFact }
    }

    /// «Упростить» as music-core offers it on one of the selection's facts, with that fact; nil where it offers it on none
    /// (its step would not run there).
    static func simpler(_ understanding: Understanding) -> (fact: Fact, way: Fact.Try)? {
        for fact in understanding.facts {
            if let way = fact.tries.first(where: { $0.id == simplifyChip }) { return (fact, way) }
        }
        return nil
    }
}
