import SwiftUI

/// The round Play of a card in a panel, Pause while its music sounds.
struct PolkaRoundPlay: View {
    let sounding: Bool
    let name: String
    var size = PolkaMeasure.wholePiecePlay
    let press: () -> Void
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: press) {
            PolkaIcon(sounding ? .pause : .play, size: PolkaMeasure.iconLarge)
                .foregroundStyle(PolkaColor.paper)
                .frame(width: size, height: size)
                .background(enabled ? PolkaColor.ink : PolkaColor.nodata, in: Circle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: size / 2))
        .accessibilityLabel(name)
        .help(name)
    }
}
