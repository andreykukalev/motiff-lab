import SwiftUI

/// The hand that sounds, on the notes' shelf (issue #1200; canvas PS-01, PS-05, B-49). Always there, with a place and without
/// one, since the hands are the piece's; they wait for the sound, and where the piece's notes do not tell the hands apart
/// they cannot act and say so. While the chords play in place of the hands (PolkaChordRound) their place is empty.
struct PolkaPieceHands: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var chords: PolkaChordRound

    var body: some View {
        if chords.on {
            Color.clear.frame(width: PolkaShelfMeasure.hands, height: PolkaSize.reach)
        } else {
            PolkaShelfHands(text: session.text, hands: session.hands, apart: session.handsApart, waits: session.soundWaits, player: session.player)
        }
    }
}

/// The three buttons in one plate (kit rules, «Полка „Место в центре“», 23.12), on the notes' shelf and the draft's: the left hand, both,
/// the right, in the order of the hands on the keyboard. One touch chooses at once, without breaking the sound; the one chosen is framed.
struct PolkaShelfHands: View {
    let text: UIText
    let hands: PlayerHands
    /// Whether the notes tell the hands apart.
    let apart: Bool
    /// Why the sound waits; nil once it can be heard.
    let waits: String?
    /// The player whose hands these are: read as they are pressed alone.
    let player: Player

    /// The buttons from the left.
    nonisolated static let order: [PlayerHands] = [.left, .both, .right]

    /// The hands that sound, where they can be heard `apart`; both where they cannot, whatever was chosen.
    nonisolated static func sounding(_ hands: PlayerHands, apart: Bool) -> PlayerHands {
        apart ? hands : .both
    }

    var body: some View {
        let waits = waits ?? (apart ? nil : text["polkaPiece.hands.together"])
        HStack(spacing: 0) {
            ForEach(Self.order, id: \.self) { button($0, waits: waits) }
        }
        .frame(width: PolkaShelfMeasure.hands, height: PolkaSize.reach)
        .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaShelfMeasure.handsRadius))
        .accessibilityElement(children: .contain)
    }

    private func button(_ hand: PlayerHands, waits: String?) -> some View {
        let title = text["polkaPiece.hands.\(hand.rawValue).spoken"]
        let chosen = Self.sounding(hands, apart: apart) == hand
        return Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            if player.sound.hands != hand { player.sound.hands = hand }
        } label: {
            sign(hand).frame(width: PolkaSize.shelfHand, height: PolkaSize.reach)
        }
        .buttonStyle(PolkaPlateStyle(chosen: chosen, cornerRadius: PolkaRadius.lg))
        .polkaUnavailable(waits)
        .help(title)
        .accessibilityLabel(title)
        .polkaSelected(chosen)
        .accessibilityIdentifier("ml-hand-\(hand.rawValue)")
    }

    /// The hand as the player sees their own: the left one the mirrored icon, both side by side.
    @ViewBuilder private func sign(_ hands: PlayerHands) -> some View {
        switch hands {
        case .left:
            PolkaIcon(.hand, size: PolkaMeasure.iconShelfQuiet).scaleEffect(x: -1)
        case .both:
            HStack(spacing: 0) {
                PolkaIcon(.hand, size: PolkaMeasure.iconMedium).scaleEffect(x: -1)
                PolkaIcon(.hand, size: PolkaMeasure.iconMedium)
            }
        case .right:
            PolkaIcon(.hand, size: PolkaMeasure.iconShelfQuiet)
        }
    }
}
