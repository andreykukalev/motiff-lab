import SwiftUI

/// How far the reading of the notes is, or that it waits for another piece's (L2-09), what may be done meanwhile and
/// «Остановить» (canvas PD-16): behind the top bar's progress and in «Распознать ноты».
struct PolkaPdfNotesProgress: View {
    /// The page being read, of how many; nil in the queue.
    let at: (page: Int, count: Int)?
    let text: UIText
    /// «Остановить»; nil once every page is read.
    let stop: (() -> Void)?
    /// What is said in place of a PDF's words: a recording's.
    var said: (title: String, more: String)?

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Text(said?.title ?? at.map { text.format("polkaPdf.notes.reading", String($0.page), String($0.count)) } ?? text["polkaPdf.notes.queued"]).polkaText(PolkaType.cardTitle)
                .accessibilityAddTraits(.isHeader)
            Text(said?.more ?? text[at == nil ? "polkaPdf.notes.queued.more" : "polkaPdf.notes.reading.more"] + (stop == nil ? "" : " " + text["polkaPdf.notes.reading.stop"])).polkaText(PolkaType.body)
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

extension PolkaPdfNotesProgress {
    /// That of the notes of `source`; nil unless they are asked for and not there yet.
    init?(_ materials: PolkaPieceMaterials, _ source: PolkaPieceSource) {
        switch materials.notes(of: source) {
        case .queued: self.init(at: nil, text: materials.text, stop: materials.readings.stop(source))
        case .reading(let page, let count):
            self.init(at: (page, count), text: materials.text, stop: materials.readings.stop(source),
                      said: source.kind == .recording ? (materials.readings.words(materials.text), materials.text["polkaRecording.read.more"]) : nil)
        case .main, .ready, .none, .refused, .others, .away: return nil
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
