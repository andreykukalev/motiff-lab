import SwiftUI

/// What a tool put in the notes or does stays while the musician goes to the list of the tools or to another of them (behavior.ru.md,
/// «‹ Инструменты»: «Переход ничего не отменяет»): the suggested fingers, the sign framed, a take that is recorded or heard. It
/// ends as the tools are closed or the notes are covered by the piece's PDF or a recording, or read at sight: a take being recorded is kept, nothing of it sounds on; the sign chosen is remembered, and framed again as «Знаки» opens; the names of the notes stay.
/// A tool opened with no place takes the line with the cursor (PolkaToolsLine).
struct PolkaToolsGoOn: ViewModifier {
    let session: PolkaPieceSession
    @Binding var open: PolkaPieceScreen.Panel?
    /// The panel open, seen or behind the notes.
    let kept: PolkaPieceScreen.Panel?
    /// The notes are in their place with the panels round them.
    let notesSeen: Bool

    private var score: ScoreController { session.score }

    /// Whether what a tool does goes on with `panel` open.
    nonisolated static func goesOn(with panel: PolkaPieceScreen.Panel?, notesSeen: Bool) -> Bool { panel?.isAmongTools == true && notesSeen }

    /// The fingers are of their place: with their panel not there to ask for the next one's, they go with it.
    nonisolated static func fingersGoWithTheirPlace(with panel: PolkaPieceScreen.Panel?) -> Bool { panel != .fingering }

    func body(content: Content) -> some View {
        content
            .onChange(of: Self.goesOn(with: kept, notesSeen: notesSeen)) { _, on in
                guard !on else { return }
                session.tools.takes.leave()
                score.fingering.close()
                score.reading.turn(to: nil)
            }
            .onChange(of: kept?.isTool == true, initial: true) { _, tool in session.offers.line.need(tool) }
            .onReceive(score.selectionModel.$selection.map { $0.map { [$0.onset, $0.end] } }.removeDuplicates().dropFirst()) { _ in
                if score.fingering.model.passage != nil, Self.fingersGoWithTheirPlace(with: kept) { score.fingering.close() }
            }
            // A note touched to pin a finger at brings the panel of the digits (E-polka-panel-8).
            .onReceive(score.fingering.model.$picked.map { $0?.noteId }.removeDuplicates().dropFirst()) { note in
                if note != nil, score.fingering.model.taking == .pinning { open = .fingering }
            }
    }
}
