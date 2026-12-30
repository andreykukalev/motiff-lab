import SwiftUI

/// What a tool put in the notes or does stays while the musician goes to the list of the tools or to another of them (behavior.ru.md,
/// «‹ Инструменты»: «Переход ничего не отменяет»): the sign framed, a take that is heard. It
/// ends as the tools are closed or the notes are covered by the piece's PDF or a recording, or read at sight; the sign chosen is remembered, and framed again as «Знаки» opens; the names of the notes and the suggested fingers stay with their switch.
/// A take being recorded, its count too, is not the panel's: it goes on whatever opens or closes over the notes (instruction of 30 December,
/// part 10), and is kept as the notes themselves go from view.
/// The open «Пальцы» also takes a touch of its place's notes for a digit.
/// A tool opened with no place takes the line with the cursor (PolkaToolsLine).
struct PolkaToolsGoOn: ViewModifier {
    let session: PolkaPieceSession
    @Binding var open: PolkaPieceScreen.Panel?
    /// The panel open, seen or behind the notes.
    let kept: PolkaPieceScreen.Panel?
    /// The notes are in their place with the panels round them.
    let notesSeen: Bool
    /// The panels are put away: the notes alone are on the screen.
    let away: Bool

    private var score: ScoreController { session.score }

    /// Whether what a tool does, but recording, goes on with `panel` open.
    nonisolated static func goesOn(with panel: PolkaPieceScreen.Panel?, notesSeen: Bool) -> Bool { panel?.isAmongTools == true && notesSeen }

    /// Whether a touch of a note asks for its digit: with «Пальцы» open, but not with the panels put away, where there is no row to choose it in.
    nonisolated static func takesNotes(with panel: PolkaPieceScreen.Panel?, notesSeen: Bool, away: Bool) -> Bool { panel == .fingering && notesSeen && !away }

    func body(content: Content) -> some View {
        content
            .onChange(of: Self.goesOn(with: kept, notesSeen: notesSeen)) { _, on in
                guard !on else { return }
                session.tools.takes.stopPlaying()
                score.reading.turn(to: nil)
            }
            .onChange(of: notesSeen) { _, seen in if !seen { session.tools.takes.leave() } }
            .onChange(of: kept?.isTool == true, initial: true) { _, tool in session.offers.line.need(tool) }
            .onChange(of: Self.takesNotes(with: kept, notesSeen: notesSeen, away: away), initial: true) { _, open in score.fingering.show(panel: open) }
            // A note touched with «Пальцы» behind the notes brings it back: its digits are there (E-polka-panel-8).
            .onReceive(score.fingering.model.$picked.map { $0?.noteId }.removeDuplicates().dropFirst()) { note in
                if note != nil, score.fingering.model.taking == .panel { open = .fingering }
            }
    }
}
