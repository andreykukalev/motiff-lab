import SwiftUI

/// What the notes' screen does as its panels go and come (PolkaPanelsAway): the place's edges show their handles only
/// while its panel is open and seen (kit «Лист на пюпитре»), the bars an answer ringed go and come with the answer
/// (BP-02), and what opens from the notes while the panels are away, a sign's «Ещё метка этому месту» or an answer's
/// action, comes with them, so it is never open unseen. VoiceOver is told that they went or are back, whatever put them
/// away (brief 4.2.16).
struct PolkaPanelsFollow: ViewModifier {
    let session: PolkaPieceSession
    let away: Bool
    /// Whether the open panel is the place's.
    let place: Bool
    /// Whether it is the assistant's.
    let answer: Bool
    /// What can be open round and over the notes, each open or not.
    let open: [Bool]
    /// What the answer put away had ringed.
    @State private var ringed: [Fact.Place] = []

    /// Whether something opened from one state to the next.
    nonisolated static func opened(_ was: [Bool], _ now: [Bool]) -> Bool {
        zip(was, now).contains { !$0 && $1 }
    }

    /// The words' key of what VoiceOver says as the panels went or are back.
    nonisolated static func said(away: Bool) -> String {
        away ? "polkaPiece.panels.hidden" : "polkaPiece.panels.shown"
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: place && !away, initial: true) { _, shown in session.score.placeHandles = shown }
            .onChange(of: away) { _, away in
                UIAccessibility.post(notification: .announcement, argument: session.text[Self.said(away: away)])
                if away {
                    ringed = answer ? PolkaPieceAssistant(session).hideShown() : []
                } else if answer, !ringed.isEmpty {
                    PolkaPieceAssistant(session).bringBackShown(ringed)
                }
            }
            .onChange(of: open) { was, now in
                if Self.opened(was, now) { session.tools.panels.bringBack() }
            }
    }
}
