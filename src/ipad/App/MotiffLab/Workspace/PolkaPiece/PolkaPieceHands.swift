import SwiftUI

/// The hand that sounds, on the notes' shelf (issue #1200; kit rules, «Полка „Место в центре“», 23.12; canvas PS-01,
/// PS-05, B-49): three buttons in one plate, the left hand, both, the right, in the order of the hands on the keyboard. One
/// touch chooses at once, without breaking the sound; the one chosen is framed. Always there, with a place and without
/// one, since the hands are the piece's; they wait for the sound, and where the piece's notes do not tell the hands apart
/// they cannot act and say so. While the chords play in place of the hands (PolkaChordRound) their place is empty.
struct PolkaPieceHands: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var chords: PolkaChordRound

    /// The buttons from the left.
    nonisolated static let order: [PlayerHands] = [.left, .both, .right]

    /// The hands that sound, where they can be heard `apart`; both where they cannot, whatever was chosen.
    nonisolated static func sounding(_ hands: PlayerHands, apart: Bool) -> PlayerHands {
        apart ? hands : .both
    }

    var body: some View {
        let waits = session.soundWaits ?? (session.handsApart ? nil : session.text["polkaPiece.hands.together"])
        HStack(spacing: 0) {
            if !chords.on {
                ForEach(Self.order, id: \.self) { button($0, waits: waits) }
            }
        }
        .frame(width: CGFloat(Self.order.count) * PolkaSize.shelfHand, height: PolkaSize.reach)
        .background(chords.on ? Color.clear : PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaMeasure.shelfHandsRadius))
        .accessibilityElement(children: .contain)
    }

    private func button(_ hands: PlayerHands, waits: String?) -> some View {
        let title = session.text["polkaPiece.hands.\(hands.rawValue).spoken"]
        let chosen = Self.sounding(session.hands, apart: session.handsApart) == hands
        return Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            if session.player.sound.hands != hands { session.player.sound.hands = hands }
        } label: {
            sign(hands)
        }
        .buttonStyle(PolkaPieceHandStyle(chosen: chosen))
        .polkaUnavailable(waits)
        .help(title)
        .accessibilityLabel(title)
        .polkaSelected(chosen)
        .accessibilityIdentifier("ml-hand-\(hands.rawValue)")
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

/// One of the three hands (PS-01): `size.shelf-hand` wide and as high as the shelf's targets; chosen, on `paper` in an `ink`
/// frame, which stays where the hands cannot be changed; pressed, `line`, which shows on the plate.
struct PolkaPieceHandStyle: ButtonStyle {
    let chosen: Bool

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
            let ink = state.enabled ? PolkaColor.ink : PolkaColor.nodata
            configuration.label
                .foregroundStyle(ink)
                .frame(width: PolkaSize.shelfHand, height: PolkaSize.reach)
                .background(chosen ? PolkaColor.paper : state.pressed ? PolkaColor.line : Color.clear, in: shape)
                .overlay { shape.strokeBorder(chosen ? ink : Color.clear, lineWidth: PolkaMeasure.selectedBorder) }
                .contentShape(shape)
                .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.lg)
        }
    }
}
