import SwiftUI

/// «Распознать ноты» of a piece that is only a PDF (canvas PD-15, PD-19, PD-21, PD-22), opened by «Распознать» in the top bar: whether the
/// iPad can read them, or on which pages (PolkaPdfNotesWords), what comes with them and «Прочитать ноты», after which the panel
/// stays and shows how far the reading is, or that it came to nothing (E-pdf-55); of a PDF whose notes cannot be got, why and
/// what can be done without them. Pages only the scan server reads are sent from a window of their own (`send`, PolkaScanSendDialog), and here
/// are where each of them is (B-78) and why they came to nothing (B-140). The canvas's hints of the metre and the key are not here: the reader
/// takes both from the page. What can be done without notes grows with the PDF's screen.
struct PolkaPdfNotesPanel: View {
    @ObservedObject var reading: PdfNotesReading
    let layout: PolkaPiecePanelLayout
    let text: UIText
    /// Opens «Распознать ноты со скана».
    let send: () -> Void
    let close: () -> Void
    @Environment(\.polkaPanelsAway) private var away

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text[reading.isSent ? "polkaPdf.scan.panel" : "polkaPdf.notes.get"], icon: .note, text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) { content }
                .foregroundStyle(PolkaColor.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ml-notes-panel")
        } footer: {
            switch reading.step {
            case .offered(let check): start(check)
            case .refused where reading.toSend != nil: foot { sendButton(.main) }
            default: EmptyView()
            }
        }
        .onAppear(perform: reading.look)
        // Stopped, or a failure told over the pages with the panel away: offered again, once the panel is seen, or a reading that
        // fails each time would never end.
        .onChange(of: reading.step == .none && !away) { _, again in if again { reading.look() } }
        .onChange(of: reading.step) { _, step in
            guard step == .failed, !away else { return }
            UIAccessibility.post(notification: .announcement, argument: text["polkaPdf.notes.failed"] + ". " + text["polkaPdf.notes.failed.more"])
        }
        // Said here, the notice over the pages does not say it again.
        .onChange(of: !away ? reading.trouble(text) : nil, initial: true) { _, why in
            guard let why else { return }
            if !reading.isTold { UIAccessibility.post(notification: .announcement, argument: text["polkaPdf.scan.failed"] + ". " + why) }
            reading.told()
        }
        // The PDF was only just found to be a scan: what will be sent is asked about at once.
        .onChange(of: reading.step) { before, step in
            if before == .looking, case .refused = step, reading.toSend != nil { send() }
        }
        // The reason was read here.
        .onDisappear(perform: reading.told)
    }

    @ViewBuilder private var content: some View {
        switch reading.step {
        case .offered(let check):
            said(PolkaPdfNotesWords.offer(check, text))
            facts("polkaPdf.notes.offer.what", [
                (.icon(.play), "polkaPdf.notes.offer.listen"), (.icon(.loop), "polkaPdf.notes.offer.repeat"),
                (.icon(.note), "polkaPdf.notes.offer.understand"),
            ])
            said(PolkaPdfNotesWords.left(check, text) ?? text["polkaPdf.notes.offer.doubt"])
        case .refused(let check) where reading.toSend != nil:
            said(PolkaPdfNotesWords.refusal(check, text))
        case .refused(let check):
            said(PolkaPdfNotesWords.refusal(check, text))
            facts("polkaPdf.notes.without.what", [
                (.icon(.metro), "polkaPdf.notes.without.metronome"), (.canvas(.sightReading), "polkaPdf.notes.without.sight"),
                (.icon(.mic), "polkaPdf.notes.without.record"),
            ])
            words("polkaPdf.notes.without.file")
        case .queued:
            PolkaPdfNotesProgress(at: nil, text: text) { reading.stop() }
        case .reading where reading.isSent, .placing where reading.isSent:
            if let sent = reading.progress.sent { PolkaScanProgress(sent: sent, text: text, stop: reading.step == .reading ? { reading.stop() } : nil) }
        case .unsent:
            PolkaScanTrouble(why: reading.trouble(text) ?? "", text: text, again: send)
        case .reading, .placing:
            PolkaPdfNotesProgress(at: (reading.page, reading.count), text: text, stop: reading.step == .reading ? { reading.stop() } : nil)
        case .ready:
            heading("polkaPdf.notes.ready")
        case .failed:
            heading("polkaPdf.notes.failed")
            words("polkaPdf.notes.failed.more")
        case .none, .looking:
            words("polkaPdf.notes.looking")
        }
    }

    private func heading(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.cardTitle).accessibilityAddTraits(.isHeader)
    }

    private func words(_ key: String) -> some View {
        said(text[key])
    }

    private func said(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.body).fixedSize(horizontal: false, vertical: true)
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

    /// Asked for here, over the piece: it goes before those asked for in the library. The pages it leaves may be sent instead, with the rest.
    private func start(_ check: PdfCheck) -> some View {
        foot {
            Button { reading.start(ahead: true) } label: { Text(PolkaPdfNotesWords.button(check, text)).frame(maxWidth: .infinity) }
                .buttonStyle(.polka(.main))
                .accessibilityIdentifier("ml-notes-read")
            if reading.toSend != nil { sendButton(.normal) }
        }
    }

    private func sendButton(_ kind: PolkaButtonStyle.Kind) -> some View {
        Button(action: send) {
            HStack(spacing: PolkaSpace.sm) {
                Text(text["polkaPdf.scan.all"])
                PolkaProMark()
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(kind))
        .accessibilityIdentifier("ml-notes-send")
    }

    private func foot(@ViewBuilder _ buttons: () -> some View) -> some View {
        VStack(spacing: PolkaSpace.sm, content: buttons)
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.md)
            .background(PolkaColor.paper)
            .overlay(alignment: .top) { PolkaRule() }
    }
}
