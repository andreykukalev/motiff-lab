import SwiftUI

/// The rows of «Сам» (`Insights/TryFirst.swift`), shown by the stream while filtered to it (`InsightsStream.tryFirst`), with
/// their top (`TryFirstTop`) pinned above the stream: the workspace's, as they act on its closed notes (`ClosedNotes`), its
/// player and its pen.
struct TryFirstRows: View {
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
        /// The selection is longer than `TryFirst.longBars`.
        var long: Bool
    }

    @ObservedObject var insights: InsightsController
    let text: UIText
    let actions: Actions

    var body: some View {
        if let understanding = insights.understanding {
            TryFirstLens(insights: insights, understanding: understanding, closed: actions.closed, memory: actions.memory, text: text, actions: actions)
        }
    }
}

/// The lens's rows over the selection's reading.
private struct TryFirstLens: View {
    @ObservedObject var insights: InsightsController
    let understanding: Understanding
    @ObservedObject var closed: ClosedNotes
    @ObservedObject var memory: TryFirstMemory
    let text: UIText
    let actions: TryFirstRows.Actions

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
            Text(text["self.advice"]).dsType(.body).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
            if actions.long {
                Text(text["self.shorter"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
            if let span = closed.span, !closed.opened {
                closedRows(span)
            }
        }
    }

    /// While the notes are closed: listening and the hints; the hands closed and «Открыть ноты» are the top's (`TryFirstTop`).
    @ViewBuilder private func closedRows(_ span: Range<Double>) -> some View {
        FlowLayout(spacing: CGFloat.ds("s-2")) {
            playButton(text["self.whole"], action: actions.whole)
            playButton(text["howto.slowly"], action: actions.slowly)
            if let hear = actions.hear {
                playButton(text["howto.right"]) { hear(true) }
                playButton(text["howto.left"]) { hear(false) }
            }
        }
        let opened = memory.opened(at: span)
        ForEach(TryFirst.hints(understanding, closed: closed.handsOffered ? (closed.hands != .left, closed.hands != .right) : nil), id: \.self) { hint in
            if opened.contains(hint) { openedHint(hint) } else { closedHint(hint, at: span) }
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
        // The walk finds a hint by this, apart from the filter chip of the same word («Ритм»).
        .accessibilityIdentifier("ml-self-hint-\(hint.rawValue)")
    }

    /// A hint opened here: its name, then what it says or shows; a drawing hint not drawn now (closed again, or opened on
    /// another visit) has «Показать в нотах»: the app never draws one by itself.
    private func openedHint(_ hint: TryFirst.Hint) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(TryFirst.title(hint, text)).dsType(.label).foregroundStyle(Color.ds("ink")).accessibilityAddTraits(.isHeader)
            if let fact = TryFirst.words(hint, understanding) { said(fact) }
            if hint == .rhythm, let span = closed.span {
                RhythmLine(insights: insights, span: span, hands: closed.hands, apart: closed.handsOffered, text: text)
            }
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
}

/// The top of «Сам», pinned under the Insights sheet's head above the stream while the lens shows (`InsightsSheet.tryFirstTop`),
/// so it is in view without scrolling, whatever hints are open (the 1.18 plan's items 5, the hands' choice «вверху линзы», and
/// 6, «Открыть ноты» «всегда на виду»): while the notes are closed the hands closed, where they can be told apart, and «Открыть ноты»;
/// once open, the check; with nothing closed (closed, then opened another way, E-self-5) only «Закрыть снова». Needs no
/// reading of the selection, so it is there while music-core reads it.
struct TryFirstTop: View {
    @ObservedObject var closed: ClosedNotes
    let text: UIText
    let actions: TryFirstRows.Actions

    var body: some View {
        if closed.span != nil, !closed.opened {
            FlowLayout(spacing: CGFloat.ds("s-2")) {
                if closed.handsOffered {
                    SegmentedChoice(
                        options: PlayerHands.allCases.map { ($0, text["self.hands.\($0.rawValue)"]) }, chosen: closed.hands,
                        label: text["self.hands"], choose: { closed.setHands($0) }
                    )
                }
                Button(text["self.open"], action: actions.openNotes)
                    .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                    .accessibilityIdentifier("ml-self-open")
            }
        } else {
            checkRows(closed.span != nil)
        }
    }

    /// Once the notes are open, the check: hear them, slowly, mark where it went otherwise, close again. With nothing closed
    /// only «Закрыть снова».
    private func checkRows(_ checking: Bool) -> some View {
        FlowLayout(spacing: CGFloat.ds("s-2")) {
            if checking {
                playButton(text["self.theseNotes"], action: actions.whole)
                playButton(text["howto.slowlyHere"], action: actions.slowly)
                Button(text["self.different"], action: actions.markDifferent)
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    .accessibilityHint(text["self.differentHint"])
            }
            Button(text["self.closeAgain"], action: actions.closeAgain)
                .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
        }
    }
}

/// A row's button that plays: its word after the play icon.
@MainActor private func playButton(_ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Label { Text(title) } icon: { Icon(name: "play", size: CGFloat.ds("icon-s")) }
    }
    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
}

/// The hint «Ритм» opened (the lead's decision 14): the selection's rhythm without pitch, as music-core writes it, engraved as
/// the Reference's music (`ReferenceNotation`), a line for each hand closed, the right above; read again when the hands
/// closed change. Nothing is drawn on the closed notes: without heads a half and a quarter look the same there.
private struct RhythmLine: View {
    @ObservedObject var insights: InsightsController
    let span: Range<Double>
    let hands: PlayerHands
    /// The hands can be told apart: with both closed, a line each.
    let apart: Bool
    let text: UIText
    @State private var rhythm: TryFirst.Rhythm?

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            if let rhythm {
                ReferenceNotation(mei: rhythm.mei, stretch: true, label: label)
                if apart, hands == .both {
                    Text(text["self.rhythm.hands"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                }
                if let doubt = rhythm.doubt {
                    Text(doubt).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .task(id: "\(span)|\(hands.rawValue)") {
            rhythm = await insights.rhythm(right: hands == .both ? nil : hands == .right)
        }
    }

    private var label: String {
        apart && hands == .both ? "\(text["self.rhythm"]). \(text["self.rhythm.hands"])" : text["self.rhythm"]
    }
}

extension TryFirst {
    /// What a hint draws on the closed notes (`ClosedNotes.show`); nil for one that is words or sound only.
    static func part(_ hint: Hint, _ understanding: Understanding) -> ClosedNotes.Part? {
        switch hint {
        case .firstNote: return fact(firstNotesFact, understanding).map { ClosedNotes.Part.notes(Set($0.places.flatMap(\.noteIds))) }
        case .roll: return .roll
        case .right: return .hand(right: true)
        case .left: return .hand(right: false)
        case .contour, .rhythm, .key, .chords, .pieces, .simpler: return nil
        }
    }
}
