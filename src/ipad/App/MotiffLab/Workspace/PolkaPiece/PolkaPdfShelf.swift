import SwiftUI

/// The shelf of a piece that is only a PDF (kit rules, «PDF без нот (PS-09)»; canvas PS-09,
/// PS-16): the piece screens' one shelf, what needs notes leaving its places empty: the metronome with «^» to its settings, in the middle the
/// pages in view, «1–2» over «из 5» with no frame, between the arrows that turn them, each with the number of the page it brings, and where
/// the notes have the speed the metronome's tempo in beats a minute. One row upright too, two in half and in a third of the screen
/// (PD-09, PD-10; `PolkaShelfLayout.alone`). Of the three at the right «Инструменты» alone (IN-46). The middle opens all the pages, the tempo's number the metronome's panel (PD-12), or closes it.
struct PolkaPdfShelf: View {
    let session: PolkaPdfSession
    let pdf: PdfController
    /// Whether the metronome's panel is open, and what opens or closes it.
    let metronomeOpen: Bool
    /// The same of «Инструменты».
    let toolsOpen: Bool
    let metronome: () -> Void
    let tools: () -> Void

    var body: some View {
        PolkaShelfRows(alone: true) {
        } metronome: {
            PolkaShelfMetronome(text: session.text, settingsOpen: metronomeOpen, settings: metronome)
        } middle: {
            PolkaPdfShelfMiddle(session: session, pdf: pdf)
        } back: {
        } speed: {
            PolkaPdfTempo(text: session.text, open: metronome)
        } edge: {
            // The middle one of the notes' three, in its place; those of «Падающие ноты» and the assistant are empty.
            PolkaShelfIconButton(icon: .tools, title: session.text["polkaPiece.tools"], selected: toolsOpen,
                                 size: CGSize(width: PolkaShelfMeasure.edgeWidth, height: PolkaSize.reach), iconSize: PolkaMeasure.iconShelfQuiet, quiet: true, action: tools)
                .accessibilityIdentifier("ml-tools")
        }
    }

    /// The pages in view as VoiceOver hears them, «Страницы 1–2 из 5»; empty before the PDF is read.
    static func spoken(_ pdf: PdfController, _ text: UIText) -> String {
        guard pdf.page > 0 else { return "" }
        let count = String(pdf.pageCount)
        return pdf.page < pdf.lastPage
            ? text.format("polkaPdf.pages.spoken", String(pdf.page), String(pdf.lastPage), count)
            : text.format("polkaPdf.page.spoken", String(pdf.page), count)
    }
}

/// The middle of the shelf while a PDF's pages are on the screen, over the piece's notes too (PS-12): the pages in view between
/// the arrows that turn them; a touch of them opens all the pages, or closes them (canvas PD-04). The pages are `shelf-pages` wide, in
/// the room of the notes' middle (`PolkaShelfMiddle.pages`), so what stands beside it is still.
struct PolkaPdfShelfMiddle: View {
    let session: PolkaPdfSession
    @ObservedObject var pdf: PdfController
    @ObservedObject private var contents: PolkaPdfContents

    init(session: PolkaPdfSession, pdf: PdfController) {
        self.session = session
        self.pdf = pdf
        contents = session.contents
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaShelfMiddle(pages: true) {
            arrow(.back, text["polkaPdf.back"])
        } place: {
            pages
        } forward: {
            arrow(.forward, text["polkaPdf.forward"])
        }
    }

    /// An arrow with the page it brings into view; at an end it is dimmed and says that there is nothing further.
    private func arrow(_ way: PolkaShelfArrow.Way, _ title: String) -> some View {
        let forward = way == .forward
        let page = session.next(forward: forward).map(String.init)
        return PolkaShelfArrow(way: way, title: title, leads: page.map { (number: $0, spoken: text.format("polkaPdf.page", $0)) },
                               why: page == nil ? text["polkaPdf.nowhere"] : nil, printed: true) {
            session.turn(forward: forward)
        }
        .disabled(pdf.page == 0)
    }

    private var pages: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        return Button { contents.toggle(pdf) } label: { numbers }
            .buttonStyle(PolkaPlaceBlockStyle())
            .background(contents.open ? PolkaColor.surface3 : Color.clear, in: shape)
            .overlay { if contents.open { shape.strokeBorder(PolkaColor.ink, lineWidth: PolkaMeasure.placeEdge).allowsHitTesting(false) } }
            .accessibilityLabel(PolkaPdfShelf.spoken(pdf, text))
            .accessibilityHint(contents.open ? "" : text["polkaPdf.all.hint"])
            .accessibilityAddTraits(contents.open ? .isSelected : [])
            .accessibilityHidden(pdf.page == 0)
            .accessibilityIdentifier("ml-pages")
    }

    private var numbers: some View {
        VStack(spacing: PolkaSpace.xs) {
            if pdf.page > 0 {
                Text(PolkaPdfSession.numbers(first: pdf.page, last: pdf.lastPage)).polkaText(PolkaType.speedValue).monospacedDigit()
                    .foregroundStyle(PolkaColor.ink)
                Text(text.format("polkaPdf.of", String(pdf.pageCount))).polkaText(PolkaType.small)
                    .foregroundStyle(PolkaColor.textMuted)
            }
        }
        .lineLimit(1)
        .modifier(PolkaPdfPagesRoom())
    }
}

/// The room of the pages in view, grown with the text size as the notes' place is (`PolkaPlaceBlock`), its numbers no larger than leaves
/// it as high.
/// Its own view, inside the text's limit of `PolkaShelfMiddle`, as the place is.
struct PolkaPdfPagesRoom: ViewModifier {
    @ScaledMetric(relativeTo: .body) private var room = PolkaShelfMeasure.pages - PolkaPlaceBlock.sides

    func body(content: Content) -> some View {
        let width = room + PolkaPlaceBlock.sides
        return content
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .frame(minWidth: PolkaPlaceBlock.leastWidth, idealWidth: width, maxWidth: width)
            .frame(minHeight: PolkaSize.reach)
    }
}

/// The metronome's own tempo where the notes have their speed (PS-09): «80» over «в минуту». It alone observes the
/// metronome, so the shelf is not drawn again as a held + steps. In a third of the screen the number is alone where the
/// speed's is (PolkaPieceTempo); its panel has − and +.
struct PolkaPdfTempo: View {
    let text: UIText
    let open: () -> Void
    @ObservedObject var metronome = Metronome.shared

    var body: some View {
        ViewThatFits(in: .horizontal) {
            tempo(compact: false)
            tempo(compact: true)
        }
    }

    private func tempo(compact: Bool) -> some View {
        let bpm = String(metronome.bpm)
        return PolkaTempo(value: bpm, caption: text["polkaPdf.perMinute"], name: text["polkaPiece.tempo.name"],
                   slower: PolkaAction(title: text["polkaPiece.slower"]) { metronome.slower() },
                   faster: PolkaAction(title: text["polkaPiece.faster"]) { metronome.faster() },
                   canSlow: metronome.bpm > Metronome.minBpm, canSpeed: metronome.bpm < Metronome.maxBpm,
                   open: PolkaAction(title: text["polkaPdf.metronome.open"], perform: open), accelerates: true, look: .shelfCount, compact: compact,
                   spoken: text.format("polkaPiece.metronome.perMinute", bpm))
    }
}
