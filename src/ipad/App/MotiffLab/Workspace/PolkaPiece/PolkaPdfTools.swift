import SwiftUI

/// «Инструменты» of a piece that is only a PDF (canvas IN-46): at the top that there is only a PDF so far, with «Распознать», or why its
/// notes cannot be read; then the cards in the musician's order (PolkaToolList), of which only «Записать себя» works without notes, the others pale
/// with «нужны ноты». The metronome has its place on the shelf.
struct PolkaPdfToolsPanel: View {
    /// The reading of its notes; nil where they could not be kept.
    let reading: PdfNotesReading?
    let takes: PolkaTakes
    @ObservedObject var cards: PolkaToolCards
    let layout: PolkaPiecePanelLayout
    let text: UIText
    let close: () -> Void
    /// Opens «Распознать ноты» in this one's place.
    let recognise: () -> Void
    /// From the top of what scrolls to the first card.
    @State private var lead = PolkaSpace.md

    var body: some View {
        ScrollViewReader { scroll in
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.tools"], icon: .tools, flush: true, row: PolkaToolsPlaceRow(place: nil, text: text),
                                text: text, close: close) {
                VStack(alignment: .leading, spacing: PolkaToolMeasure.gap) {
                    Group {
                        if let reading {
                            PolkaPdfOnly(reading: reading, text: text, recognise: recognise)
                        } else {
                            PolkaCard { PolkaPdfOnly.title(text) }
                        }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { lead = PolkaSpace.md + $0 + PolkaToolMeasure.gap }
                    PolkaToolList(cards: cards, text: text, scroll: scroll, lead: lead) { tool in
                        PolkaToolFace(look: look(tool), detail: tool == .takes && !cards.acting.contains(tool) ? untilStopped : nil) { cards.press(tool) }
                    } content: { tool in
                        if tool == .takes { PolkaPdfTakesContents(takes: takes, text: text) }
                    }
                }
                .padding(PolkaSpace.md)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ml-tools-panel")
            } footer: {
                EmptyView()
            }
        }
    }

    private func look(_ tool: PolkaTool) -> PolkaToolLook {
        guard tool == .takes else { return .waits(text["polkaPiece.tools.needNotes"]) }
        return cards.acting.contains(tool) ? .acting : cards.opened.contains(tool) ? .open : .folded
    }

    private var untilStopped: PolkaToolDetail {
        PolkaToolDetail(shown: text["polkaPdf.tools.untilStopped"], spoken: text["polkaPdf.tools.untilStopped"])
    }
}

/// «У пьесы пока только PDF»: whether its notes can be read is looked for as this shows, and «Распознать» opens the way to
/// them; of a PDF whose notes cannot be got the reason stands there instead (PD-19, PD-22).
private struct PolkaPdfOnly: View {
    @ObservedObject var reading: PdfNotesReading
    let text: UIText
    let recognise: () -> Void
    @Environment(\.dynamicTypeSize) private var size

    /// What is said under the title.
    private var more: String {
        switch reading.step {
        case .refused(let check): PolkaPdfNotesWords.refusal(check, text)
        case .none, .looking: text["polkaPdf.notes.looking"]
        case .offered: text["polkaPdf.tools.pdfOnly.more"]
        case .queued: text["polkaPdf.notes.queued.more"]
        case .reading, .placing: text["polkaPdf.notes.reading.more"]
        case .ready: text["polkaPdf.notes.ready"]
        case .failed: text["polkaPdf.notes.failed"]
        }
    }

    private var refused: Bool { if case .refused = reading.step { true } else { false } }

    var body: some View {
        PolkaCard {
            // The button beside the words, in a large text under them.
            let line = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: PolkaSpace.md)) : AnyLayout(HStackLayout(spacing: PolkaSpace.md))
            line { parts }
        }
        .onAppear(perform: reading.look)
    }

    @ViewBuilder private var parts: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Self.title(text)
            Text(more).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if !refused {
            Button(text["polkaPiece.source.recognise"], action: recognise)
                .buttonStyle(.polka(.normal, place: .panel))
                .fixedSize()
                .accessibilityIdentifier("ml-tools-recognise")
        }
    }

    static func title(_ text: UIText) -> some View {
        Text(text["polkaPdf.tools.pdfOnly"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// What «Записать себя» of a piece that is only a PDF holds (canvas IN-46): the record card and the takes made over its pages, the newest first, with
/// neither a place nor the notes' sound to compare them with. They are kept with the PDF, apart from those of notes read later, whose
/// places are the notes' (`PolkaTakes.wire(pdf:)`).
struct PolkaPdfTakesContents: View {
    @ObservedObject var takes: PolkaTakes
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaPanelHeading(title: text["polkaPiece.takes.new"])
            PolkaTakeRecordCard(takes: takes, waits: takes.piece == nil ? text["polkaPiece.takes.shownOnly"] : nil,
                                spoken: text["polkaPiece.takes"], text: text) {
                Text(text["polkaPiece.takes"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).accessibilityHidden(true)
            }
            if let problem = takes.problem { PolkaTakeProblem(problem: problem, text: text) }
            if !takes.takes.isEmpty {
                PolkaPanelHeading(title: text["polkaPdf.takes.heading"], count: takes.takes.count).padding(.top, PolkaSpace.xs)
                ForEach(takes.takes) { take in
                    PolkaTakeRow(take: take, stretch: nil, wave: takes.waves[take.id], playing: takes.playing == take.id,
                                 waits: takes.recording ? text["polkaPiece.takes.recording"] : nil, text: text,
                                 play: { takes.play(take) }, compare: nil, remove: { takes.remove(take) },
                                 hearClick: { takes.hearClick($0, of: take) })
                }
            }
            PolkaTakesKept(words: text["polkaPdf.takes.note"])
        }
        .padding(.vertical, PolkaSpace.xs)
        .polkaToolRow()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-takes-panel")
    }
}
