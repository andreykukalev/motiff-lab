import SwiftUI

/// What a tool put in the notes or does stays while the musician goes to the list of the tools or to another of them (behavior.ru.md,
/// «‹ Инструменты»: «Переход ничего не отменяет»): the suggested fingers, the sign framed, a take that is recorded or heard. It
/// ends as the tools are closed or the piece's PDF covers the notes: a take being recorded is kept, nothing of it sounds on.
struct PolkaToolsGoOn: ViewModifier {
    let session: PolkaPieceSession
    @Binding var open: PolkaPieceScreen.Panel?
    /// The panel open, seen or behind the notes.
    let kept: PolkaPieceScreen.Panel?
    let overPdf: Bool

    private var score: ScoreController { session.score }

    /// Whether what a tool does goes on with `panel` open.
    static func goesOn(with panel: PolkaPieceScreen.Panel?, overPdf: Bool) -> Bool { panel?.isAmongTools == true && !overPdf }

    /// The fingers are of their place: with their panel not there to ask for the next one's, they go with it.
    static func fingersGoWithTheirPlace(with panel: PolkaPieceScreen.Panel?) -> Bool { panel != .fingering }

    func body(content: Content) -> some View {
        content
            .onChange(of: Self.goesOn(with: kept, overPdf: overPdf)) { _, on in
                guard !on else { return }
                session.tools.takes.leave()
                score.fingering.close()
                score.reading.closeSigns()
            }
            .onReceive(score.selectionModel.$selection.map { $0.map { [$0.onset, $0.end] } }.removeDuplicates().dropFirst()) { _ in
                if Self.fingersGoWithTheirPlace(with: kept) { score.fingering.close() }
            }
            // A note touched to pin a finger at brings the panel of the digits (E-polka-panel-8).
            .onReceive(score.fingering.model.$picked.map { $0?.noteId }.removeDuplicates().dropFirst()) { note in
                if note != nil, score.fingering.model.taking == .pinning { open = .fingering }
            }
    }
}
