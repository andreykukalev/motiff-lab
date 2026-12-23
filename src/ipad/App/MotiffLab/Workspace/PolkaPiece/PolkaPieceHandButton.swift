import SwiftUI

/// The hand that sounds, on the notes' shelf (kit rules, «Семь правок», 23.12; canvas PS-01, PS-08, B-105): always there,
/// with a place and without one, since the hands are the piece's. A touch goes both, left, right, both (Andrei, 23.12:
/// the left hand first); with one hand it is lit and its letter, «П» or «Л», names the hand the app plays. VoiceOver:
/// «Руки: Правая. Сменить». It waits for the sound, and where the piece's notes do not tell the hands apart it cannot
/// act and says so.
struct PolkaPieceHandButton: View {
    @ObservedObject var session: PolkaPieceSession

    /// The hand after `hands`, as a touch goes.
    nonisolated static func next(after hands: PlayerHands) -> PlayerHands {
        switch hands {
        case .both: .left
        case .left: .right
        case .right: .both
        }
    }

    /// The hand that sounds alone, where the hands can be heard `apart`; nil for both.
    nonisolated static func alone(_ hands: PlayerHands, apart: Bool) -> PlayerHands? {
        apart && hands != .both ? hands : nil
    }

    var body: some View {
        let text = session.text
        let alone = Self.alone(session.hands, apart: session.handsApart)
        let waits = session.soundWaits ?? (session.handsApart ? nil : text["polkaPiece.hands.together"])
        PolkaShelfIconButton(icon: .hand, title: text.format("polkaPiece.hands.spoken", text["polkaPiece.hands.\((alone ?? .both).rawValue)"]),
                             selected: alone != nil, unavailable: waits, iconSize: PolkaMeasure.iconShelfEdge) {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            session.player.sound.hands = Self.next(after: session.hands)
        }
        .overlay(alignment: .bottomTrailing) {
            if let alone, waits == nil {
                Text(text["polkaPiece.hands.letter.\(alone.rawValue)"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                    // In the target's corner: larger, it would cover the hand it stands beside.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .padding(PolkaSpace.sm)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityIdentifier("ml-hand")
    }
}
