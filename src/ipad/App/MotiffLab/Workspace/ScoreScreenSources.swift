import SwiftUI

/// The switch of all the piece's views and the Sources sheet (version 0.6; decision record
/// 0030). The working notes are this screen; the first PDF is the PDF view of PDF | Notes; another PDF or photos, and other
/// Notes, open on a screen of their own over this one, read-only, from a copy never saved; a version opens its page in
/// the sheet, as Other versions did; a recording's sound is heard from a capsule under the bar. A view is switched to, not
/// opened (1.7.1, Andrei 2026-11-29: «Это переключатель между нотами»): its screen comes and goes with no slide, and other
/// Notes carry the piece's switch in their bar (`ShownSwitch`), where the working notes take it back.
extension ScoreScreenContent {
    /// A view of the switch on a screen of its own over the score, its piece closed in music-core as it goes.
    struct ShownView: Identifiable {
        let piece: OpenPiece
        /// Shown as a PDF (another original) rather than as notes.
        let pdf: Bool
        /// A draft's view opened with its map and the assistant on its first place (v1.5 d-11).
        var assisting = false
        /// The view of the switch shown (other Notes, a draft), whose name the piece's switch marks in the view's bar.
        var view: String?
        var id: Int32 { piece.id }

        /// The number a view was shown under, closed in music-core once its screen has gone.
        static func close(_ id: Int32) {
            Task {
                // After the screen's own leaving, which still reads the piece.
                try? await Task.sleep(for: .seconds(2))
                _ = await MusicCore.run { MusicCore.close(piece: id) }
            }
        }
    }

    /// Whether the switch of all views and Sources are there: never on a view shown over the piece (0030).
    var sourcesOn: Bool { panels.sourcesOn }

    /// The Sources sheet in Other versions' place.
    var sourcesSheet: some View {
        SourcesSheet(
            sources: sources, versions: sourcesModel, originals: originals, text: text, current: currentView,
            close: { change(.close(.versions)) },
            back: panels.fromMore.contains(.versions) ? (label: text["bar.more"], action: { backToMore(.versions) }) : nil,
            versionStatus: sourcesModel.status, newDraft: { draftSheet = workspace.newDraft() }
        )
    }

    /// The «В черновик» sheet (ScoreWorkspaceDrafts.swift), over the screen; once a fragment is added the screen says
    /// where it went, and a new draft opens (`openMade`).
    @ViewBuilder func draftSheetScreen(_ request: DraftSheetRequest) -> some View {
        if let owner = workspace.draftOwner(under: pieceUnder) {
            DraftSheet(
                request: request, sources: owner, text: text,
                added: { told in
                    draftSheet = nil
                    // Into another piece's draft, its own toast says so, with «Открыть» (`toastsOverSelection`).
                    if let told { score.showNotice(told.key, told.values) }
                },
                made: { draft, assisting in
                    madeDraft = (draft, assisting)
                    // Swiped away while the draft was made, the sheet has gone already: it opens now (E-draft14-2).
                    if draftSheet == nil { openMade() } else { draftSheet = nil }
                },
                // Only where Sources and the switch are, which show a draft's view with its map (E-drafts-2).
                assists: panels.sourcesOn,
                assistLabel: DraftAssistantLabel(text: text),
                cancel: { draftSheet = nil }
            )
        }
    }

    /// Over the selection's toast: that of a fragment just added to another piece's draft, with «Открыть» (v1.2, collage),
    /// that of an edit of the phrases, with its Undo or Redo (ScorePhraseEdits.swift), and that of a fingering suggestion
    /// kept, with «Отменить» (FingeringCard.swift). Only on the screen in sight: not
    /// behind a view shown over the piece, whose owner is the same and which shows it itself.
    @ViewBuilder var toastsOverSelection: some View {
        if shownView == nil, let owner = workspace.draftOwner(under: pieceUnder) {
            DraftElsewhereToast(owner: owner, text: text, open: openElsewhere)
        }
        PhraseEditToast(selectionModel: selectionModel, score: score, text: text)
        FingeringKeptToast(fingering: score.fingering, score: score, text: text)
    }

    /// «Открыть» on that toast: the other piece opens in this one's place, its screen showing that draft's view, handed over
    /// as a view picked on the PDF's switch is (`SourcesHandover`); this piece is kept first (`ScoreWorkspace.openElsewhere`).
    /// On a view shown over the piece, `openFile` is the piece's under it, which does that and closes the view. Nil where
    /// there is no way.
    private var openElsewhere: ((DraftChoice.Elsewhere) async -> Void)? {
        guard let openFile else { return nil }
        let shown = viewing != nil
        return { [workspace] other in
            SourcesHandover.show(other.draft, on: other.file)
            if shown { await openFile(other.file, .tick(0)) } else { await workspace.openElsewhere(other.file, at: .tick(0), openFile) }
        }
    }

    /// The views shown over the score, the sources read as the screen opens, and a variation only tried left before the
    /// Sources sheet writes the project file.
    func sourcing(_ content: some View) -> some View {
        content
            .fullScreenCover(item: $shownView) { view in shownViewScreen(view) }
            .sheet(item: $draftSheet, onDismiss: openMade) { request in draftSheetScreen(request) }
            .task(id: sourcesOn) { await workspace.loadSources(reopen: reopen, pick: pickView) }
            .onChange(of: panels[.versions]) { _, open in workspace.sourcesOpened(open) }
    }

    /// A draft just made on the sheet (v1.14 plan item 1), once the sheet has gone (a cover is not presented while a sheet
    /// goes): its view over the score with the toast «Создан черновик «…» · Отменить», as the key's and the guitar's
    /// (`ScoreWorkspace.showDraft`), and after «С ассистентом · Pro» (v1.5 d-11) its map open and the assistant on ①. On
    /// notes shown over the piece, through the piece's switch in their bar (E-bar-3), as a tap on the draft's tab there
    /// (E-draft14-1); with no switch, the toast waits on the piece.
    private func openMade() {
        guard let made = madeDraft else { return }
        madeDraft = nil
        if sourcesOn {
            Task { await workspace.showDraft(made.id, assisting: made.assisting) { switchShown(to: $0) } }
        } else if let underSwitch, let tab = pieceUnder?.layers.views.first(where: { $0.id == made.id }) {
            underSwitch.pick(tab)
        }
    }

    /// The view shown now: the working notes (the recording heard is over the view, not one: v0.10, finding 24; a draft's
    /// view is shown over it), or on other Notes shown over the piece, those; from the press on, the view picked while it
    /// opens (`ScoreWorkspace.viewAsked`, the lead's decision 3 of 1.12).
    var currentView: String? { workspace.viewAsked ?? underSwitch?.current ?? sources.layers.working }

    /// The views for the bar's switch, and what picking one does; nil while the switch is off. On other Notes shown over
    /// the piece, the piece's (1.7.1).
    var switchLayers: SourceLayers? { underSwitch?.layers ?? (sourcesOn ? sources.layers : nil) }
    var switchPick: ((SourceLayers.ViewEntry) -> Void)? {
        if let underSwitch { return underSwitch.pick }
        guard sourcesOn else { return nil }
        return { view in pickView(view) }
    }

    /// A view picked in the switch or its menu (ScoreWorkspace.pickView), with what only the screen has: its way to the
    /// piece's other view, its texts and the cover a view is shown on.
    func pickView(_ view: SourceLayers.ViewEntry) {
        workspace.pickView(view, switchView: switchView, text: text) { switchShown(to: $0) }
    }

    /// Shows a view of the switch over the score, or (nil) the score again, in place: no cover slides up or down, as the
    /// switch changes what the page shows rather than opening a screen (1.7.1).
    func switchShown(to view: ShownView?) {
        // Another view over the piece (a draft, other Notes): the piece's closed notes open (lane `closed`).
        if view != nil { workspace.closedNotes.end() }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { shownView = view }
    }

    /// The piece's switch in the bar of other Notes or a draft shown over it: the working notes close the view, a PDF
    /// closes it and turns this screen to the PDF, another view takes its place.
    private func shownSwitch(_ view: ShownView) -> ShownSwitch? {
        guard let current = view.view else { return nil }
        let working = sources.layers.working
        return ShownSwitch(layers: sources.layers, current: workspace.viewAsked ?? current, close: { switchShown(to: nil) }) { entry in
            guard entry.id != current else { return }
            if entry.id == working || entry.kind == "original" { switchShown(to: nil) }
            if entry.id != working { pickView(entry) }
        }
    }

    /// The screen of a view shown over the piece, with the recording heard under its bar (v0.10, finding 24: `heardOver`,
    /// as over the PDF linked in Files); its piece is closed in music-core once the screen has gone.
    func shownViewScreen(_ view: ShownView) -> some View {
        Group {
            if view.pdf {
                PdfScreen(piece: view.piece, linked: true, readOnlyNote: text["sources.sheet.viewOnly"])
            } else if view.piece.draft != nil {
                // Opened again in its place after each step (v1.1), closing each number it was open under itself.
                ShownDraftScreen(piece: view.piece, owner: sources, viewing: text["sources.sheet.viewOnly"], assisting: view.assisting)
            } else {
                ScoreScreen(piece: view.piece, viewing: text["sources.sheet.viewOnly"], openFile: openFile.map { open in { (file: URL, landing: Landing) async in
                    // The piece under the view, kept, opens it, the view closing first.
                    switchShown(to: nil)
                    await workspace.openElsewhere(file, at: landing, open)
                } })
            }
        }
        // The piece's switch in the view's bar, a draft's too: its way back to the piece's notes (E-bar-3).
        .environment(\.shownSwitch, shownSwitch(view))
        .heardOver(sources)
        .environmentObject(account)
        .environmentObject(settings)
        // Its bar keeps Back, which closes it: the library opens from the piece under it (spec library-on-call §2).
        .environment(\.openLibrary, nil)
        .onDisappear {
            if view.piece.draft == nil { ShownView.close(view.piece.id) }
        }
    }
}

/// The switch of the piece that other Notes (1.7.1) or a draft (v1.11, E-bar-3) are shown over: its views, the one shown,
/// what a pick does and how the view closes, so the view's bar shows the piece's switch where its own would be and Back
/// closes it with no slide.
struct ShownSwitch {
    let layers: SourceLayers
    let current: String
    let close: () -> Void
    let pick: (SourceLayers.ViewEntry) -> Void
}

private struct ShownSwitchKey: EnvironmentKey {
    static var defaultValue: ShownSwitch? { nil }
}

extension EnvironmentValues {
    /// The switch of the piece under the view on screen; nil on the piece itself.
    var shownSwitch: ShownSwitch? {
        get { self[ShownSwitchKey.self] }
        set { self[ShownSwitchKey.self] = newValue }
    }
}
