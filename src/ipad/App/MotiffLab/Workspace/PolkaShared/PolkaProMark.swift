import SwiftUI

/// «Pro» beside what a way leads to (canvas B-26, B-04): `brass-text` in a frame of its colour, corners `radius.xs`.
struct PolkaProMark: View {
    var body: some View {
        Text(verbatim: "Pro")
            .polkaText(PolkaType.appLabel)
            .foregroundStyle(PolkaColor.brassText)
            .padding(.horizontal, PolkaSpace.xs)
            .padding(.vertical, PolkaSpace.xxs)
            .overlay {
                RoundedRectangle(cornerRadius: PolkaRadius.xs)
                    .strokeBorder(PolkaColor.brassText, lineWidth: PolkaMeasure.controlBorderWidth)
            }
    }
}
