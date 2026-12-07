import SwiftUI

/// The PDF screen's strips (v1.7 e-2, as the notes' `ScoreScreenBars`): the bar, the top strip's row, with the way back,
/// the title (the Contents), the switch of views or the PDF tag, the mode, «Вид», «Инструмент», the bookmark and More
/// (v1.11, plan item 1: the notes' places, the bookmark in Insights' place); what hangs under the top strip; the bottom
/// shelf with «Распознать ноты» where the notes' doors stand (v1.15), the Notes' key (v1.13) and the metronome.
extension PdfScreen {
    /// `landscape`: the screen's shape, for «Вид страницы».
    func bar(width: CGFloat, landscape: Bool) -> some View {
        TopBar(width: width, pages: pageText) {
            barLeading
            if let sourceLayers, toNotes != nil || withoutNotes {
                // The switch of all the piece's views (version 0.6), as on the score; a PDF alone has none. Sources is in More.
                if sourceLayers.shownViews.count < 2 { Tag(text: text["pdf.title"], kind: .assumed) }
                SourcesViewSwitch(layers: sourceLayers, current: viewAsked ?? PdfScreen.documentView, text: text, pick: pickView, openSources: openSources)
            } else if let toNotes {
                PdfNotesSwitch(onPdf: viewAsked == nil, text: text, other: toNotes)
            } else {
                Tag(text: text["pdf.title"], kind: .assumed)
            }
            // Why this PDF takes no pen or bookmark: it is read where it lies, after the places it shares with the notes.
            if linked { Tag(text: readOnlyNote ?? text["originals.linkFiles"], kind: .assumed) }
        } actions: {
            barActions(landscape: landscape, compact: false)
        } compact: {
            barActions(landscape: landscape, compact: true)
        }
    }

    /// Under the top strip, over the pages, what hung under the floating bar, as on the notes (E-score-3): the library's
    /// recognition of this PDF, the Pen's palette and the recording heard over the pages (v0.10, finding 24).
    var underStrip: some View {
        VStack(alignment: .trailing, spacing: CGFloat.ds("s-2")) {
            if let file = background.file, let line = background.line {
                line(handingOver) { Task { await openBackgroundNotes(file) } }
            }
            if pdf.penOn {
                PdfPenPalette(pdf: pdf, text: text)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            if let heard = PerformanceCapsule.sources(over: pieceUnder, own: sources, switchOn: sourceLayers != nil) {
                PerformanceCapsule(sources: heard, text: text)
            }
        }
        .hungUnderTopStrip()
        .animation(.easeOut(duration: 0.16), value: pdf.penOn)
    }

    /// The bottom shelf's content, as the notes' (`ScoreScreenContent.bottomShelf`), always there so the pages never move (E-pdf-3):
    /// in its middle, where the notes' shelf has them, «Распознать ноты» while there are no notes (v1.15, in the doors'
    /// place), the Notes' key (v1.13, E-key-5) and the metronome, with its word, since the shelf holds little else
    /// (`wordItem`, v1.11, E-shelf-7). It starts the metronome at once with its pill for the beats and the tapped tempo,
    /// which stands in its place until it is put away; held, a slide sets its tempo (#521 section 15).
    var shelf: some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            readNotesDoor
            notesKeyButton
            metronomeItem
        }
    }

    /// The metronome, or its pill while open.
    private var metronomeItem: some View {
        ZStack {
            if metronomeOpen {
                MetronomePill(metronome: metronome, text: text) {
                    metronome.stop()
                    metronomeOpen = false
                }
                .transition(.opacity)
            } else {
                wordItem("metronome", text["transport.metronome"], on: metronome.running, action: toggleMetronome)
                    .modifier(MetronomeHold(metronome: metronome, text: text, toggle: toggleMetronome))
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: metronomeOpen)
    }

    /// Notes in PDF | Notes: the notes read from this PDF, in this piece or the one they were read into; for the PDF linked
    /// in Files, which is only ever shown over its notes, those notes again (#495 BUG-02: it showed a tag in the switch's
    /// place, so «Ноты» was missing though the notes were right under it). Nil for a PDF with no notes yet.
    var toNotes: (() -> Void)? {
        if linked { return { dismiss() } }
        guard switchView != nil, piece.other != nil else { return nil }
        return { Task { await showNotes() } }
    }

    /// «Распознать ноты» on the shelf, where the notes' doors stand (v1.15 plan item 1: a PDF without notes has no doors;
    /// in the bar since Andrei's word of 2026-11-11, «in More it was not found»), with one line of what it opens: while the
    /// PDF has pages and no notes yet, not while the piece is recognised in the background, whose line under the bar
    /// stands in its place. Where the shelf is short the line goes first (E-doors-9).
    @ViewBuilder private var readNotesDoor: some View {
        if let readNotesAction, pdf.pageCount > 0, !background.reading {
            ViewThatFits(in: .horizontal) {
                readNotesItem(readNotesAction, line: true)
                readNotesItem(readNotesAction, line: false)
            }
        }
    }

    private func readNotesItem(_ action: @escaping () -> Void, line: Bool) -> some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            Button(action: action) {
                HStack(spacing: CGFloat.ds("s-2")) {
                    Icon(name: "roll", size: CGFloat.ds("icon-s"))
                    Text(text["pdf.readNotes"]).lineLimit(1)
                    if hosted { Tag(text: "Pro", kind: .saved) }
                }
            }
            .buttonStyle(DSItemStyle(on: readingOpen))
            .disabled(pdf.original == nil)
            .accessibilityLabel(text["pdf.readNotes"])
            .accessibilityValue(hosted ? "Pro" : "")
            .accessibilityHint(text["pdf.readNotesLine"])
            .accessibilityIdentifier("ml-shelf-read-notes")
            if line {
                // Read by VoiceOver as the button's hint, so not twice.
                Text(text["pdf.readNotesLine"]).dsType(.caption).foregroundStyle(Color.ds("ink-2")).lineLimit(1).accessibilityHidden(true)
            }
        }
        .fixedSize()
    }

    /// Back and the title, which opens the Contents, as on the score.
    private var barLeading: some View {
        BarLeading(title: piece.title, contentsOpen: $contentsOpen, text: text) { dismiss() }
            .stripPopover(isPresented: $contentsOpen) {
                PdfContents(pdf: pdf, text: text, parts: openParts) { page in
                    contentsOpen = false
                    pdf.go(to: page)
                }
            }
    }

    private func toggleMetronome() {
        metronome.toggle()
        metronomeOpen = metronome.running
    }

    /// The notes' actions in their places (v1.11, plan item 1, VIEW-04): how the pages are used (the mode: Navigate or the
    /// Pen; nothing on a PDF's pages is selected or edited), «Вид» (the notes' «Вид страницы», v1.7 e-4), «Инструмент», then
    /// the bookmark for the page where the notes have Insights, which a picture has none of, and More (Sources, the Circle,
    /// Download). The metronome is the shelf's since v1.7 e-2. A PDF linked in Files takes no pen or bookmark.
    @ViewBuilder private func barActions(landscape: Bool, compact: Bool) -> some View {
        if !linked {
            ModeButton(chosen: pdf.penOn ? .pen : .navigate, text: text, unavailable: [.select], compact: compact) { mode in
                if mode == .pen && !pdf.penOn { pdf.pen.writeOnChoosing() }
                pdf.penOn = mode == .pen
            }
        }
        ViewButton(
            menu: PageViewMenu(model: pageViews, landscape: landscape, text: text, zoomed: { [pdf] in pdf.zoomed }) { [pdf] in pdf.restoreSize() },
            text: text, compact: compact
        )
        instrumentButton(compact: compact)
        if !linked {
            // E-bar-1: in Insights' place, so the rest stand where the notes' bar has them.
            Button {
                Task { await pdf.toggleBookmark() }
            } label: {
                BarIcon(name: "bookmark")
            }
            .buttonStyle(BarActionStyle(on: pdf.currentBookmark != nil))
            .disabled(pdf.page == 0)
            .accessibilityLabel(text["pdf.bookmarkPage"])
            .accessibilityAddTraits(pdf.currentBookmark != nil ? .isSelected : [])
        }
        BarMoreButton(open: $more, text: text) {
            PdfMore(pdf: pdf, text: text, openSources: sourceLayers == nil ? nil : {
                more = false
                sourcesOpen = true
            }, openReference: {
                more = false
                referenceOpen = true
            })
        }
    }

    /// «Инструмент» on the PDF (v1.9, v1.10 E-key-5): offered while the piece has Notes whose choice is known by their
    /// project id (`OtherView.project`), with the instrument as on the Notes; the PDF is a picture, so any change is kept
    /// for the Notes and opens them, where it applies. No Notes, no button.
    @ViewBuilder private func instrumentButton(compact: Bool) -> some View {
        if let toNotes, notesInstrument.offered {
            InstrumentButton(
                menu: InstrumentMenu(model: notesInstrument, text: text, save: nil) { change in if notesInstrument.choose(change) { toNotes() } },
                text: text, compact: compact
            )
        }
    }

    /// «Тональность» of the Notes on the PDF's shelf, where the Notes' shelf has it (v1.13; in «Инструмент» in v1.10,
    /// spec «Другая тональность» 6, E-key-5): offered as «Инструмент» is; nothing is read on the PDF, so it says the move
    /// alone («Тональность: +3»), and a key chosen is kept for the Notes, which open in it. No Notes, no button.
    @ViewBuilder private var notesKeyButton: some View {
        if let toNotes, notesKey.offered {
            KeyButton(model: notesKey, text: text, choose: { semitones in if notesKey.choose(semitones) { toNotes() } }, save: nil)
        }
    }

    /// "p. 2 of 5", or "pp. 2–3 of 5" with two pages to a row.
    private var pageText: String? {
        guard pdf.page > 0 else { return nil }
        return pdf.page == pdf.lastPage
            ? text.format("bar.page", String(pdf.page), String(pdf.pageCount))
            : text.format("bar.pages", String(pdf.page), String(pdf.lastPage), String(pdf.pageCount))
    }

    /// «Пьесы в этом файле» from the Contents, for a PDF kept in the piece.
    private var openParts: (() -> Void)? {
        guard !linked else { return nil }
        return {
            contentsOpen = false
            partsOpen = true
        }
    }
}
