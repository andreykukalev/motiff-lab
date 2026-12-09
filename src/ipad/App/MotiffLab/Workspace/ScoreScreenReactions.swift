import SwiftUI

/// The screen's covers, sheets and reactions, as modifiers the layers are wrapped in (`ScoreScreenContent.page`, in the
/// order `following(sourcing(checking(watching(wired(…)))))`): each reaction calls the workspace in one line, and their
/// order is the one docs/code-map/ipad/workspace.md pins («The order the view must keep»).
extension ScoreScreenContent {
    /// What the screen hands its controllers when it appears, and the project file written when it goes.
    func wired(_ content: some View) -> some View {
        content
            .toolbar(.hidden, for: .navigationBar)
            .task { await workspace.appeared() }
            // A new interface language saves the piece and opens it again where it is; not a view shown over the piece.
            .handsOver(piece: viewing == nil ? piece.id : nil) { await workspace.handOverForLanguage() }
            .onDisappear { workspace.disappeared() }
            .overlay {
                // The pencil palette, opened by the Pencil's double tap or squeeze (#479 item 8), over everything else.
                if let call = penModel.pencilPalette {
                    PencilPalette(holder: penModel, call: call, text: text, modes: score.ringModes)
                }
            }
            .animation(.easeOut(duration: 0.16), value: penModel.pencilPalette)
            .onChange(of: scenePhase) { _, phase in workspace.scenePhaseChanged(phase) }
    }

    /// The drawers and sheets: what covers the page, and one of them at a time.
    func watching(_ content: some View, covered: CGFloat, contentsSide: Bool) -> some View {
        content
            .onChange(of: player.hearingAlone) { _, alone in workspace.hearingAloneChanged(alone) }
            .onChange(of: covered) { _, height in workspace.coveredChanged(height) }
            .onChange(of: contentsSide) { _, side in workspace.contentsSideChanged(side) }
            .onChange(of: panels[.contents]) { _, open in workspace.contentsChanged(open) }
            .onChange(of: focusModel.focused) { _, focused in workspace.focusChanged(focused) }
            .onChange(of: focusModel.focused && focusModel.asRoll) { _, shown in workspace.focusRollChanged(shown, dark: colorScheme == .dark) }
            .onChange(of: panels[.roll]) { _, open in workspace.rollDrawerChanged(open, dark: colorScheme == .dark) }
            .onChange(of: guitar.shown != nil) { _, on in workspace.guitarShownChanged(on, dark: colorScheme == .dark) }
            .onChange(of: checkModel.check) { _, _ in workspace.checkChanged() }
            .onChange(of: selectionModel.phrases?.anchors) { _, _ in workspace.phraseAnchorsChanged() }
            .onChange(of: panels[.insights]) { _, open in workspace.insightsChanged(open) }
    }

    /// Check and Other versions take the place of the other drawers and sheets, and go when one of them opens. The Settings sheet comes
    /// over the score, and the score and the roll follow each change at once.
    func checking(_ content: some View) -> some View {
        content
            .fullScreenCover(isPresented: Binding(get: { dna != nil }, set: { if !$0 { dna = nil } })) {
                if let map = dna {
                    DnaScreen(
                        map: map, title: piece.title, player: player, text: text,
                        close: { dna = nil },
                        showInScore: { range, openInsights in
                            dna = nil
                            Task {
                                await selectFromMap(range)
                                if openInsights { change(.open(.insights)) }
                            }
                        },
                        addBookmarks: { await contents.addForm() },
                        ask: {
                            // The map gives way to the score with the assistant beside it, on the whole piece.
                            dna = nil
                            assistant.open(wholePiece: true, selection: selectionModel.selection)
                        },
                        keyNote: keyModel.factsNote(text),
                        playNow: playFromMap,
                        slowly: slowlyAt,
                        guitar: guitar.shown != nil,
                        art: .reference
                    )
                    .environment(\.chordCard, .glance(text)) // the one chord card, on the scheme's chords too
                }
            }
            // The PDF linked where it lies in Files (version 0.3): read from there, shown, never written into the piece.
            .fullScreenCover(item: $originals.linkedPdf, onDismiss: { originals.closeLinkedPdf() }) { pdf in
                PdfScreen(piece: pdf, linked: true).heardOver(sources).environmentObject(account).environment(\.openLibrary, nil)
            }
            .task(id: piece.id) { await workspace.loadOriginals() }
            .overlay(alignment: .center) {
                // Opening the linked PDF from the bar: iOS may first download it from iCloud Drive or Google Drive.
                if originals.loading != nil && !panels[.versions] {
                    HStack(spacing: CGFloat.ds("s-2")) {
                        ProgressView()
                        Text(text["originals.loading"]).dsType(.label).foregroundStyle(Color.ds("ink"))
                    }
                    .padding(CGFloat.ds("s-4"))
                    .modifier(FloatingSurface())
                }
            }
            .sheet(isPresented: panel(.reference), onDismiss: { referenceStart = nil }) {
                ReferenceSheet(text: text, settings: settings, piece: piece.id, keyNote: keyModel.factsNote(text), start: referenceStart)
            }
            // «Жесты» from More (v1.12): every gesture, and the first hints again.
            .sheet(isPresented: panel(.gestures)) {
                GesturesSheet(hints: FirstHints.shared, text: text)
            }
            .sheet(isPresented: panel(.settings)) {
                SettingsSheet(settings: settings, account: account, text: text, pieceOverrides: marksModel.pieceOverrides, clearPiece: { marksModel.clearOverrides() },
                              back: panels.fromMore.contains(.settings) ? (label: text["bar.more"], action: { backToMore(.settings) }) : nil)
            }
            .onChange(of: settings.values) { _, _ in workspace.settingsChanged() }
            .onChange(of: panels.placeFromMoreOpen) { _, open in workspace.placeFromMoreChanged(open) }
            .onChange(of: panels[.check]) { _, open in workspace.checkDrawerChanged(open) }
            .onChange(of: panels[.versions]) { _, open in workspace.sourcesChanged(open) }
            .onChange(of: panels.otherPlaceOpen(focused: focusModel.focused)) { _, open in workspace.otherPlaceChanged(open) }
    }

    /// What follows the selection, the player and the fact chosen.
    func following(_ content: some View) -> some View {
        content
            .onChange(of: focusModel.version) { _, version in workspace.focusVersionChanged(version) }
            .onChange(of: insights.chosen) { _, chosen in workspace.factChosen(chosen) }
            .onChange(of: colorScheme) { _, scheme in workspace.appearanceChanged(scheme) }
            .onChange(of: workspace.rollPlace) { _, place in workspace.rollPlaceChanged(place) }
            .onChange(of: player.tick) { _, tick in workspace.playerMoved(tick) }
            .onChange(of: player.state) { old, state in workspace.playerStateChanged(from: old, to: state) }
            .onChange(of: selectionModel.selection) { _, selection in workspace.selectionChanged(selection) }
            .onChange(of: player.loop) { _, loop in workspace.loopChanged(loop) }
            .onChange(of: checkModel.noteEditor) { _, editor in workspace.noteEditorChanged(editor) }
            .onChange(of: focusModel.playRange) { old, new in workspace.whatPlaysChanged(from: old, to: new) }
    }

    /// The piece's map («Карта пьесы», v1.15; Piece DNA before), the one way to open it, from the shelf's piece door
    /// (`SelectionActions`) or the Contents' memo: the map music-core gives for the piece as it is now, with its tempo, the
    /// selection as its first idea. Tells `PieceIntro` the map was opened («Карта пьесы» filled no more).
    func openDna() {
        // E-dna-1: asked again while the map of a long piece is still worked out (the door pressed twice), nothing more starts.
        guard !dnaOpening else { return }
        dnaOpening = true
        let id = piece.id
        Task {
            let map = await DnaMap.read(piece: id, request: DnaMap.request)
            dnaOpening = false
            guard let map else { return }
            workspace.mapRead(map)
            workspace.intro.openedMap()
            dna = map
        }
    }

    /// A passage the map leaves for: selected on the score, and in view («По страницам»: its page opens, spec score-reading
    /// §4.1; «Лентой» as before). Changes the selection and the page shown.
    private func selectFromMap(_ range: Range<Double>) async {
        await score.select(range.lowerBound, range.upperBound)
        if score.turnsPages { await score.reveal(range.lowerBound) }
    }

    /// «Вся карта» on the Contents' memo (v1.15 plan item 3): the Contents close and the map opens over the score.
    func openMapFromContents() {
        change(.close(.contents)) // E-memo-2: at once; the map opens once (openDna, E-dna-1)
        openDna()
    }

    /// «Медленно» on a place of work on the map (v1.15 «Полоса работы») and «Медленно здесь» on one in «Как сыграть»'s «Где
    /// трудно» (v1.16): the map, if open, gives way to the notes with the place's bars selected and in view, looped speeding
    /// up as «Как сыграть»'s «Медленно». Changes the selection, the player's loop, pace and transport.
    func slowlyAt(_ range: Range<Double>) {
        dna = nil
        Task {
            await selectFromMap(range)
            playSlowly()
        }
    }

    /// «Сыграть сразу» on the map (v1.15 plan item 4, lead decision 5): the map gives way to the notes with the entry's
    /// passage selected and in view. A chip is tried there as Insights tries a way, its variation in place with Keep and
    /// Leave at the stream's top, and loops; with «Играть вместе» the original's right hand sounds instead, for the player to
    /// play the entry against it (the hands the shelf shows). The motif loops as written with the roll open. Changes the
    /// selection, the panels, the player's hands, loop and transport.
    func playFromMap(_ entry: DnaIntro.Entry, words: String, together: Bool) {
        dna = nil
        Task {
            await selectFromMap(entry.range)
            guard let chip = entry.chip else {
                change(.open(.roll))
                score.playSelection(looped: true, on: player)
                return
            }
            change(.open(.insights))
            await insights.load(piece: piece.id, selection: selectionModel.selection)
            await insights.tryWay(Fact.Try(id: chip, label: words))
            guard together, insights.trial != nil, player.handsHeld.canSeparate, let range = score.focusModel.playRange?.range else { return }
            player.hands = .right
            player.hear(.original, over: range)
        }
    }
}
