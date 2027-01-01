import SwiftUI

/// How many there are, on a plate at a heading (canvas SP-01, EV-01): `track`, 28 high and no narrower.
struct PolkaNumberPlate: View {
    let number: Int

    var body: some View {
        Text(String(number)).polkaText(PolkaType.label).monospacedDigit().foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minWidth: PolkaMeasure.numberPlate, minHeight: PolkaMeasure.numberPlate)
            .background(PolkaColor.track, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
    }
}
