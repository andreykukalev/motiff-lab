import SwiftUI

/// «Сам» (v1.18 «Сначала сам», plan items 1, 3, 4 and 6): one lens of the stream, first among its chips while the door «Сам»
/// has closed the selection's notes (`ClosedNotes`, the one owner of what is closed). It says one thing unasked, how to
/// begin; it plays the selection whole, slowly or a hand alone, the same calls as «Как сыграть»; it closes one hand where
/// the hands can be told apart; it lists the hints as closed rows, each opened by a tap, from the lightest; and «Открыть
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

    /// What the screen does for the lens, built by Workspace, which holds the player, the score and the pen.
    struct Actions {
        let closed: ClosedNotes
        let memory: TryFirstMemory
        /// «Целиком», «▶ Эти ноты»: the selection looped, both hands.
        var whole: () -> Void
        /// «Правая», «Левая»: one hand looped (`HowToPlay.Actions.hear`); nil where the hands cannot be told apart.
        var hear: ((_ right: Bool) -> Void)?
        /// «Медленно», «Медленно здесь»: the loop speeding up (`ScoreScreenContent.playSlowly`).
        var slowly: () -> Void
        /// «Открыть ноты»: every note shows again and the door is passed. Changes `closed` and the path.
        var openNotes: () -> Void
        /// «Закрыть снова»: the selection closed again, the same hands, no hint drawn. Changes `closed`.
        var closeAgain: () -> Void
        /// «Здесь было иначе»: the Pen on with the amber colour bars, for the player to mark. Changes the pen.
        var markDifferent: () -> Void
        /// «В ролле»: the roll's drawer opened. Changes the panels.
        var showRoll: () -> Void
        /// The selection is longer than `longBars`.
        var long: Bool
    }

    static func fact(_ id: String, _ understanding: Understanding) -> Fact? {
        understanding.tryFirst.first { $0.id == id }
    }

    /// The hints music-core can answer here, in their order (E-self-3): a line, a key or chords it cannot name are left
    /// out; «Ритм» and «В ролле» always; «Из каких кусков» and «Сначала проще» as «Как сыграть» offers them; a hand's notes
    /// only where the hands can be told apart and that hand is closed.
    static func hints(_ understanding: Understanding, handsOffered: Bool, hands: ClosedNotes.Hands) -> [Hint] {
        Hint.allCases.filter { hint in
            switch hint {
            case .contour: fact(contourFact, understanding) != nil
            case .rhythm, .roll: true
            case .firstNote: !(fact(firstNotesFact, understanding)?.places.isEmpty ?? true)
            case .key: fact(keyFact, understanding) != nil
            case .chords: fact(chordsFact, understanding) != nil
            case .pieces: HowToPlay.figures(understanding) != nil
            case .simpler: HowToPlay.simpler(understanding) != nil
            case .right: handsOffered && hands != .left
            case .left: handsOffered && hands != .right
            }
        }
    }

    /// What a hint draws on the closed notes (`ClosedNotes.show`); nil for one that is words or sound only.
    static func part(_ hint: Hint, _ understanding: Understanding) -> ClosedNotes.Part? {
        switch hint {
        case .rhythm: return .rhythm
        case .firstNote: return fact(firstNotesFact, understanding).map { ClosedNotes.Part.notes(Set($0.places.flatMap(\.noteIds))) }
        case .roll: return .roll
        case .right: return .hand(right: true)
        case .left: return .hand(right: false)
        case .contour, .key, .chords, .pieces, .simpler: return nil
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

/// The rows of «Сам», shown while the stream is filtered to it.
struct TryFirstRows: View {
    @ObservedObject var insights: InsightsController
    let understanding: Understanding
    @ObservedObject var closed: ClosedNotes
    @ObservedObject var memory: TryFirstMemory
    let text: UIText
    let actions: TryFirst.Actions

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
            Text(text["self.advice"]).dsType(.body).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
            if actions.long {
                Text(text["self.shorter"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
            if let span = closed.span, !closed.opened {
                closedRows(span)
            } else {
                openedRows(closed.span != nil)
            }
        }
    }

    /// While the notes are closed: listening, the hands closed, the hints, and «Открыть ноты».
    @ViewBuilder private func closedRows(_ span: Range<Double>) -> some View {
        FlowLayout(spacing: CGFloat.ds("s-2")) {
            play(text["self.whole"], action: actions.whole)
            play(text["howto.slowly"], action: actions.slowly)
            if let hear = actions.hear {
                play(text["howto.right"]) { hear(true) }
                play(text["howto.left"]) { hear(false) }
            }
        }
        if closed.handsOffered {
            SegmentedChoice(
                options: ClosedNotes.Hands.allCases.map { ($0, text["self.hands.\($0.rawValue)"]) }, chosen: closed.hands,
                label: text["self.hands"], choose: { closed.setHands($0) }
            )
        }
        let opened = memory.opened(at: span)
        ForEach(TryFirst.hints(understanding, handsOffered: closed.handsOffered, hands: closed.hands), id: \.self) { hint in
            if opened.contains(hint) { openedHint(hint) } else { closedHint(hint, at: span) }
        }
        Button(text["self.open"], action: actions.openNotes)
            .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
            .accessibilityIdentifier("ml-self-open")
    }

    /// Once the notes are open, the check: hear them, slowly, mark where it went otherwise, close again. With nothing closed
    /// (the selection was closed and then opened by another way, E-self-5) only «Закрыть снова».
    @ViewBuilder private func openedRows(_ checking: Bool) -> some View {
        FlowLayout(spacing: CGFloat.ds("s-2")) {
            if checking {
                play(text["self.theseNotes"], action: actions.whole)
                play(text["howto.slowlyHere"], action: actions.slowly)
                Button(text["self.different"], action: actions.markDifferent)
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    .accessibilityHint(text["self.differentHint"])
            }
            Button(text["self.closeAgain"], action: actions.closeAgain)
                .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
        }
    }

    /// A hint not opened here: its name, a tap opens it (drawn on the notes where it draws, E-self-4).
    private func closedHint(_ hint: TryFirst.Hint, at span: Range<Double>) -> some View {
        Button {
            memory.open(hint, at: span)
            reveal(hint)
        } label: {
            Label { Text(TryFirst.title(hint, text)) } icon: { Icon(name: "plus", size: CGFloat.ds("icon-s")) }
        }
        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        .accessibilityHint(text["self.hintClosed"])
    }

    /// A hint opened here: its name, then what it says; a drawing hint not drawn now (closed again, or opened on another
    /// visit) has «Показать в нотах»: the app never draws one by itself.
    private func openedHint(_ hint: TryFirst.Hint) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(TryFirst.title(hint, text)).dsType(.label).foregroundStyle(Color.ds("ink")).accessibilityAddTraits(.isHeader)
            if let fact = TryFirst.words(hint, understanding) { said(fact) }
            if hint == .pieces, let fact = HowToPlay.figures(understanding) {
                ForEach(fact.places.indices, id: \.self) { PlaceLine(fact: fact, index: $0, insights: insights, text: text) }
            }
            if hint == .simpler, let simpler = HowToPlay.simpler(understanding) {
                SimplerButton(insights: insights, simpler: simpler, text: text)
            }
            if let part = TryFirst.part(hint, understanding), !closed.shown.contains(part) {
                Button(text["circle.show"]) { reveal(hint) }.buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    /// A hint's fact as music-core says it, with its doubt (E-self-6) and, where the hands are the app's guess, that it is.
    @ViewBuilder private func said(_ fact: Fact) -> some View {
        Text(fact.text).dsType(.body).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
        if fact.id == TryFirst.firstNotesFact, fact.certainty == "inferred" {
            Text(text["howto.handsGuessed"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
        }
        if let doubt = fact.doubt {
            Text(doubt).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// What a hint shows besides its words: drawn on the notes, and «В ролле» opens the roll too. Changes `closed` and
    /// the panels.
    private func reveal(_ hint: TryFirst.Hint) {
        if let part = TryFirst.part(hint, understanding) { closed.show(part) }
        if hint == .roll { actions.showRoll() }
    }

    private func play(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { Text(title) } icon: { Icon(name: "play", size: CGFloat.ds("icon-s")) }
        }
        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
    }
}
