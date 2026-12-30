import SwiftUI

/// «Инструменты» of a piece that is only a PDF (kit behaviour, «Инструменты без выбора места»; canvas IN-46): at the top that there
/// is only a PDF so far, with «Распознать», or why its notes cannot be read; then what works without notes, «Записать себя», and the tools
/// that need them, pale with «нужны ноты». «Падающие ноты» and the metronome have their places on the shelf.
struct PolkaPdfToolsPanel: View {
    /// The reading of its notes; nil where they could not be kept.
    let reading: PdfNotesReading?
    @ObservedObject var takes: PolkaTakes
    let layout: PolkaPiecePanelLayout
    let text: UIText
    let close: () -> Void
    /// Opens «Распознать ноты» and «Записать себя» in this one's place.
    let recognise: () -> Void
    let record: () -> Void

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.tools"], icon: .tools, text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let reading {
                    PolkaPdfOnly(reading: reading, text: text, recognise: recognise)
                } else {
                    PolkaCard { PolkaPdfOnly.title(text) }
                }
                PolkaCard {
                    VStack(alignment: .leading, spacing: 0) {
                        PolkaMoreItem(title: text["polkaPiece.takes"], sign: .icon(.mic), close: {}, action: record)
                            .accessibilityIdentifier("ml-tools-takes")
                        ForEach(Self.waiting, id: \.title) { tool in
                            PolkaRule(colour: PolkaColor.hair)
                            PolkaMoreItem(title: text[tool.title], sign: .icon(tool.icon), reason: text["polkaPiece.tools.needNotes"], close: {}, action: {})
                                .polkaUnavailable(text["polkaPiece.tools.needNotes"])
                        }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ml-tools-panel")
        }
        // A take goes on while the list is read: it is seen, with its «Стоп».
        .overlay(alignment: .bottom) { PolkaTakeSign(takes: takes, text: text).padding(PolkaSpace.sm).polkaCatches(overNotes: true) }
    }

    /// The tools of the notes, in the order they stand over them.
    private static let waiting: [(title: String, icon: PolkaIconName)] = [
        ("polkaPiece.hidden.hide", .eyeoff), ("polkaPiece.rhythm", .rhythm), ("polkaPiece.chords", .loop), ("polkaPiece.reading", .read),
    ]
}

/// «У пьесы пока только PDF»: whether its notes can be read is looked for as this shows, and «Распознать» opens the way to
/// them; of a PDF whose notes cannot be got the reason stands there instead (PD-19, PD-22).
private struct PolkaPdfOnly: View {
    @ObservedObject var reading: PdfNotesReading
    let text: UIText
    let recognise: () -> Void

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
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Self.title(text)
                    Text(more).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
                }
                if !refused {
                    Button(text["polkaPiece.source.recognise"], action: recognise)
                        .buttonStyle(.polka(.normal, place: .panel))
                        .accessibilityIdentifier("ml-tools-recognise")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear(perform: reading.look)
    }

    static func title(_ text: UIText) -> some View {
        Text(text["polkaPdf.tools.pdfOnly"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// «Записать себя» of a piece that is only a PDF (canvas IN-46): the record card and the takes made over its pages, the newest first, with
/// neither a place nor the notes' sound to compare them with. They are kept with the PDF, apart from those of notes read later, whose
/// places are the notes' (`PolkaTakes.wire(pdf:)`).
struct PolkaPdfTakesPanel: View {
    @ObservedObject var takes: PolkaTakes
    let layout: PolkaPiecePanelLayout
    let text: UIText
    let close: () -> Void

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.takes"], icon: .mic, text: text, close: close) {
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
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ml-takes-panel")
        }
    }
}
