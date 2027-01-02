import SwiftUI

/// «Распознавание не удалось» (canvas B-140): why, that nothing is lost, and the way to send the pages again; in the panel of the notes and in
/// «Материалы пьесы».
struct PolkaScanTrouble: View {
    let why: String
    let text: UIText
    let again: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            Text(text["polkaPdf.scan.failed"]).polkaText(PolkaType.cardTitle).accessibilityAddTraits(.isHeader)
            Text(why + " " + text["polkaPdf.scan.failed.kept"]).polkaText(PolkaType.body).fixedSize(horizontal: false, vertical: true)
            Button(text["polkaPdf.scan.again"], action: again).buttonStyle(.polka(.main, place: .panel))
                .accessibilityIdentifier("ml-scan-again")
        }
        .foregroundStyle(PolkaColor.ink)
        .padding(PolkaSpace.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .leading) { Rectangle().fill(PolkaColor.danger).frame(width: PolkaRecordMeasure.readCautionBar) }
        .polkaRaised()
        .accessibilityElement(children: .contain)
    }
}

private struct PolkaSendsScanKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// Opens «Распознать ноты со скана» of the PDF on the screen; nil on any other screen.
    var polkaSendsScan: (() -> Void)? {
        get { self[PolkaSendsScanKey.self] }
        set { self[PolkaSendsScanKey.self] = newValue }
    }
}
