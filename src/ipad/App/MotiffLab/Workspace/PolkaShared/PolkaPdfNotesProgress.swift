import SwiftUI

/// How far the reading of the notes is, what may be done meanwhile and «Остановить» (canvas PD-16): behind the top bar's
/// progress and in «Распознать ноты».
struct PolkaPdfNotesProgress: View {
    let page: Int
    let count: Int
    let text: UIText
    /// «Остановить»; nil once every page is read.
    let stop: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Text(text.format("polkaPdf.notes.reading", String(page), String(count))).polkaText(PolkaType.cardTitle)
                .accessibilityAddTraits(.isHeader)
            Text(text["polkaPdf.notes.reading.more"] + (stop == nil ? "" : " " + text["polkaPdf.notes.reading.stop"])).polkaText(PolkaType.body)
                .fixedSize(horizontal: false, vertical: true)
            if let stop {
                Button(action: stop) {
                    Text(text["polkaPdf.notes.stop"]).frame(maxWidth: .infinity)
                }
                .buttonStyle(.polka(.normal))
                .accessibilityIdentifier("ml-notes-stop")
            }
        }
    }
}

/// How far the reading is, a ring filled from its top.
struct PolkaPdfNotesRing: View {
    let done: Double

    var body: some View {
        let line = PolkaPdfMeasure.notesRingLine
        ZStack {
            Circle().stroke(PolkaColor.line, lineWidth: line)
            Circle().trim(from: 0, to: min(max(done, 0), 1)).stroke(PolkaColor.ink, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.radians(-.pi / 2))
        }
        .frame(width: PolkaPdfMeasure.notesRing, height: PolkaPdfMeasure.notesRing)
        .accessibilityHidden(true)
    }
}
