import SwiftUI

/// The place kept after the last arrow (kit rules, «Полка»): «Подсказка», which opens the hints, while the place's notes are hidden (canvas
/// B-09). Else it is empty, and nothing beside it moves.
struct PolkaPieceShelfHint: View {
    /// For whether the sound has loaded.
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject private var hiding: PolkaHiddenNotes
    /// The hints are open.
    @State private var hints = false

    init(session: PolkaPieceSession) {
        self.session = session
        hiding = session.tools.hiding
    }

    var body: some View {
        if hiding.hidden {
            PolkaShelfIconButton(icon: .info, title: session.text["polkaPiece.hidden.hint"], selected: hints,
                                 size: CGSize(width: PolkaSize.backButton, height: PolkaSize.reach)) { hints.toggle() }
                .polkaPopover(isPresented: $hints, arrowEdge: .bottom) {
                    PolkaHintsCard(hints: PolkaHiddenHints(hiding: hiding, rhythm: session.tools.rhythm, text: session.text, soundWaits: session.soundWaits))
                }
                .onDisappear { hints = false }
                .accessibilityIdentifier("ml-hints")
        }
    }
}
