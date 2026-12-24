import SwiftUI

/// What the notes' screen does as its panels go and come (PolkaPanelsAway): the place's edges show their handles only
/// while its panel is open and seen (kit «Лист на пюпитре»), and what opens from the notes while the panels are away, a
/// sign's «Ещё метка этому месту» or an answer's action, comes with them, so it is never open unseen.
struct PolkaPanelsFollow: ViewModifier {
    let session: PolkaPieceSession
    let away: Bool
    /// Whether the open panel is the place's.
    let place: Bool
    /// What can be open round and over the notes, each open or not.
    let open: [Bool]

    /// Whether something opened from one state to the next.
    nonisolated static func opened(_ was: [Bool], _ now: [Bool]) -> Bool {
        zip(was, now).contains { !$0 && $1 }
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: place && !away, initial: true) { _, shown in session.score.placeHandles = shown }
            .onChange(of: open) { was, now in
                if Self.opened(was, now) { session.tools.panels.bringBack() }
            }
    }
}
