import SwiftUI

/// What a tool put in the notes or does stays while the musician goes to the list of the tools or to another of them (behavior.ru.md,
/// «‹ Инструменты»: «Переход ничего не отменяет»): the sign framed, a take that is recorded or heard. It
/// ends as the tools are closed or the notes are covered by the piece's PDF or a recording, or read at sight: a take being recorded is kept, nothing of it sounds on; the sign chosen is remembered, and framed again as «Знаки» opens; the names of the notes and the suggested fingers stay with their switch.
/// The part of «Помощь в чтении» its open card shows is the one in the notes, and «Пальцы» also takes a touch of its place's notes for a digit.
/// A tool whose card opens with no place takes the line with the cursor (PolkaToolsLine).
struct PolkaToolsGoOn: ViewModifier {
    let session: PolkaPieceSession
    @ObservedObject var cards: PolkaToolCards
    @Binding var open: PolkaPieceScreen.Panel?
    /// The panel open, seen or behind the notes.
    let kept: PolkaPieceScreen.Panel?
    /// The notes are in their place with the panels round them.
    let notesSeen: Bool
    /// The panels are put away: the notes alone are on the screen.
    let away: Bool

    private var score: ScoreController { session.score }

    /// Whether what a tool does goes on with `panel` open.
    nonisolated static func goesOn(with panel: PolkaPieceScreen.Panel?, notesSeen: Bool) -> Bool { panel?.isAmongTools == true && notesSeen }

    /// Whether a touch of a note asks for its digit: with the card of «Помощь в чтении» open on «Пальцы» (`help`), but not with the panels put away, where
    /// there is no row to choose it in.
    nonisolated static func takesNotes(with panel: PolkaPieceScreen.Panel?, help: ReadingHelp?, notesSeen: Bool, away: Bool) -> Bool {
        panel == .tools && help == .fingers && notesSeen && !away
    }

    /// The part of «Помощь в чтении» whose card is open; nil while it is folded.
    private var help: ReadingHelp? { cards.expanded.contains(.reading) ? cards.help : nil }

    /// The tools that need a place: those of the open cards, and the rhythm behind «Ритм места» and while it sounds or is counted, which has nothing without one.
    private var needing: Set<PolkaTool> {
        (kept == .tools ? cards.aboutPlace : kept == .rhythmFacts ? [.rhythm] : []).union(cards.acting.intersection([.rhythm]))
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: Self.goesOn(with: kept, notesSeen: notesSeen)) { _, on in
                if !on { session.tools.takes.leave() }
            }
            .onChange(of: Self.goesOn(with: kept, notesSeen: notesSeen) ? help : nil, initial: true) { _, help in
                score.reading.turn(to: help)
                // The tools closed: they open again on the part that is in the notes, so opening them takes nothing away.
                if help == nil, let shown = score.reading.model.inNotes { cards.help = shown }
            }
            .onChange(of: open) { before, now in
                // Not by a note touched, whose digits are what is looked at.
                if before == nil, now == .tools, score.fingering.model.picked == nil { cards.reopened() }
            }
            // One more tool asks for a line; a place taken off with one open does not (E-toolsline-5).
            .onChange(of: needing, initial: true) { before, now in
                if now.isEmpty || !now.isSubset(of: before) { session.offers.line.need(!now.isEmpty) }
            }
            .onChange(of: Self.takesNotes(with: kept, help: help, notesSeen: notesSeen, away: away), initial: true) { _, takes in score.fingering.show(panel: takes) }
            // A note touched with «Пальцы» behind the notes brings it back: its digits are there (E-polka-panel-8).
            .onReceive(score.fingering.model.$picked.map { $0?.noteId }.removeDuplicates().dropFirst()) { note in
                if note != nil, score.fingering.model.taking == .panel { open = .tools }
            }
    }
}
