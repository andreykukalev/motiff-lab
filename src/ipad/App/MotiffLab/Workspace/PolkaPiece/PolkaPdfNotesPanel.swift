import SwiftUI

/// «Получить ноты» of a piece that is only a PDF (canvas PD-15, PD-19), opened from «Ещё»: whether the iPad can read them,
/// what comes with them and «Прочитать ноты», after which the panel stays and shows how far the reading is, or that it came
/// to nothing (E-pdf-54); for a scan, or a PDF drawn in a way the reader does not know, that they
/// cannot be got and what can be done without them. The canvas's hints of the metre and the key are not here: the reader
/// takes both from the page. What can be done without notes grows with the PDF's screen.
struct PolkaPdfNotesPanel: View {
    @ObservedObject var reading: PdfNotesReading
    let layout: PolkaPiecePanelLayout
    let text: UIText
    let close: () -> Void

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPdf.notes.get"], icon: .note, text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) { content }
                .foregroundStyle(PolkaColor.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ml-notes-panel")
        } footer: {
            if reading.step == .offered { start }
        }
        .onAppear(perform: reading.look)
        // Stopped, or a failure told over the pages with the panel away: offered again.
        .onChange(of: reading.step) { _, step in if step == .none { reading.look() } }
        // The reason was read here.
        .onDisappear(perform: reading.told)
    }

    @ViewBuilder private var content: some View {
        switch reading.step {
        case .offered:
            words("polkaPdf.notes.offer")
            facts("polkaPdf.notes.offer.what", [
                (.icon(.play), "polkaPdf.notes.offer.listen"), (.icon(.loop), "polkaPdf.notes.offer.repeat"),
                (.icon(.note), "polkaPdf.notes.offer.understand"),
            ])
            words("polkaPdf.notes.offer.doubt")
        case .refused(let scan):
            words(scan ? "polkaPdf.notes.scan" : "polkaPdf.notes.unknown")
            facts("polkaPdf.notes.without.what", [
                (.icon(.metro), "polkaPdf.notes.without.metronome"), (.canvas(.sightReading), "polkaPdf.notes.without.sight"),
            ])
            words("polkaPdf.notes.without.file")
        case .reading, .placing, .ready:
            PolkaPdfNotesProgress(reading: reading, text: text)
        case .failed:
            Text(text["polkaPdf.notes.failed"]).polkaText(PolkaType.cardTitle).accessibilityAddTraits(.isHeader)
            words("polkaPdf.notes.failed.more")
        case .none, .looking:
            words("polkaPdf.notes.looking")
        }
    }

    private func words(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.body).fixedSize(horizontal: false, vertical: true)
    }

    /// The heading `key` and its rows, each a sign and the key of its words.
    @ViewBuilder private func facts(_ key: String, _ rows: [(sign: PolkaMoreItem.Sign, words: String)]) -> some View {
        PolkaPanelHeading(title: text[key])
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows, id: \.words) { row in
                HStack(spacing: PolkaSpace.md) {
                    row.sign.drawn(PolkaMeasure.iconMedium).accessibilityHidden(true)
                    words(row.words)
                }
                .padding(.horizontal, PolkaSpace.xs)
                .frame(minHeight: PolkaSize.controlCompact)
            }
        }
    }

    private var start: some View {
        Button(action: reading.start) { Text(text["polkaPdf.notes.read"]).frame(maxWidth: .infinity) }
        .buttonStyle(.polka(.main))
        .accessibilityIdentifier("ml-notes-read")
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.md)
        .background(PolkaColor.paper)
        .overlay(alignment: .top) { PolkaRule() }
    }
}
