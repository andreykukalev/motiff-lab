import SwiftUI

/// What the notes' screen does as its panels go and come (PolkaPanelsAway): the place's edges show their handles only
/// while its panel is open and seen (kit «Лист на пюпитре»), the bars an answer or the observation ringed go and
/// come with it (BP-02), and what opens from the notes while the panels are away, a sign's «Ещё метка этому месту» or an answer's
/// action, comes with them, so it is never open unseen. What a touch of the paper closes before the panels is named here
/// too (BP-01): the open strip, the card of the work's trace and the place's panel. VoiceOver is told that they went or are back, whatever put them
/// away (brief 4.2.16).
struct PolkaPanelsFollow: ViewModifier {
    let session: PolkaPieceSession
    let away: Bool
    /// The place's panel, open or not.
    let place: Binding<Bool>
    /// Whether it is the assistant's.
    let answer: Bool
    /// What can be open round and over the notes, each open or not.
    let open: [Bool]
    /// What the answer or the observation put away had ringed.
    @State private var ringed: [Fact.Place] = []

    /// Whether something opened from one state to the next.
    nonisolated static func opened(_ was: [Bool], _ now: [Bool]) -> Bool {
        zip(was, now).contains { !$0 && $1 }
    }

    /// The words' key of what VoiceOver says as the panels went or are back.
    nonisolated static func said(away: Bool) -> String {
        away ? "polkaPiece.panels.hidden" : "polkaPiece.panels.shown"
    }

    /// The place's panel closed, if it is open.
    static func closing(_ panel: Binding<Bool>) -> @MainActor () -> Bool {
        return {
            guard panel.wrappedValue else { return false }
            panel.wrappedValue = false
            return true
        }
    }

    /// The card of the work's trace closed, if one is open.
    static func closing(_ trace: PolkaWorkTrace) -> @MainActor () -> Bool {
        return {
            guard trace.opened != nil else { return false }
            trace.closeCard()
            return true
        }
    }

    func body(content: Content) -> some View {
        content
            .onAppear {
                session.tools.panels.onTop = [session.strip.takeClosing, Self.closing(session.tools.trace), Self.closing(place)]
            }
            .onChange(of: place.wrappedValue && !away, initial: true) { _, shown in session.score.placeHandles = shown }
            .onChange(of: away) { _, away in
                UIAccessibility.post(notification: .announcement, argument: session.text[Self.said(away: away)])
                let observation = session.offers.observation
                if away {
                    ringed = answer || observation.marks(session.score.ringed) ? PolkaPieceAssistant(session).hideShown() : []
                } else if !ringed.isEmpty, answer || observation.marks(ringed) {
                    PolkaPieceAssistant(session).bringBackShown(ringed)
                }
            }
            .onChange(of: open) { was, now in
                if Self.opened(was, now) { session.tools.panels.bringBack() }
            }
    }
}

extension Binding where Value == PolkaPieceScreen.Panel? {
    /// The place's panel, open or not. It holds the screen's state alone and never the screen, so what closes it may be kept
    /// (PolkaPanelsAway.onTop).
    @MainActor var place: Binding<Bool> {
        Binding<Bool>(get: { wrappedValue == .place }, set: { open in
            if open { wrappedValue = .place } else if wrappedValue == .place { wrappedValue = nil }
        })
    }
}
