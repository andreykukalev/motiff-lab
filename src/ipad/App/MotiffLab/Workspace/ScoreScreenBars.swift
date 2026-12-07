import SwiftUI

/// The two strips of «Пюпитр» (spec score-reading §3, v1.7 e-1) and what stands at their edges over the page: the top strip
/// holds the bar (Expand's focus bar in focus) and, on a draft's view, the draft's pill under it, on Für Elise the first
/// hint (v1.12), on a piece's first open «Знакомство» (v1.15); the bottom shelf holds
/// the pill, with Undo and Redo at its left end, the chip back to the playing beside Play and the doors (v1.15): a
/// selection's, or with none the piece's. Under the top strip, over the page, hangs what the player opened
/// there (the recording heard, the chosen mode's options). The bar and the pills are their own views
/// (`ScoreBar`, `FocusBar`, `Pill`, `DraftAssemblyPill`), handed what they show and the actions they call; this is where
/// they stand and what they are handed.
extension ScoreScreenContent {
    /// The top strip's content (`Strips`, the PDF's and the recording's too, so Back, the Contents, the title and the
    /// switch stand where theirs have them, VIEW-04): the bar or the focus bar, `barWidth` wide, and a draft's pill or the
    /// first hint under it.
    /// `landscape`: the screen's shape, for «Вид страницы».
    func topStrip(barWidth: CGFloat, landscape: Bool) -> some View {
        VStack(alignment: .trailing, spacing: CGFloat.ds("s-1")) {
            if focusModel.focused {
                FocusBar(score: score, selectionModel: selectionModel, focusModel: focusModel, player: player, variationRange: variationRange, text: text)
            } else {
                ScoreBar(title: piece.title, pages: score.pages, text: text, mode: $score.mode, penModel: penModel, checkModel: checkModel,
                         layers: LayersList(score: score, marksModel: marksModel, checkModel: checkModel, text: text, hasVersions: hasVersions), panels: panels, change: change, pdf: workspace.toPdf(switchView), openReference: { change(.open(.reference)) },
                         problem: player.problem ?? score.problem, askAboutPiece: askAboutPiece, sourceLayers: switchLayers, currentView: currentView, pickView: switchPick, viewing: viewing,
                         viewNote: sourcesModel.engraved.note(text), width: barWidth,
                         // E-frame-7: only the piece's own working notes; a view shown over the piece writes nothing.
                         recordingFrame: viewing == nil ? RecordingFrameInfo(sources: sources, text: text) : nil,
                         pageView: PageViewMenu(model: pageViews, landscape: landscape, text: text, zoomed: { [weak score] in score?.zoomed ?? false }, larger: largerNotesChoice) { [weak score] in score?.restoreSize() },
                         instrument: guitar.offered ? instrumentMenu : nil) { if let underSwitch { underSwitch.close() } else { dismiss() } }
            }
            if !focusModel.focused, let draft = piece.draft {
                DraftAssemblyPill(score: score, model: score.draftModel, player: player, draft: draft, text: text)
            }
            // The first hints, on Für Elise alone (v1.12, the lead's decision 2): docked here, so the page makes room for them
            // (E-first-11); none in «Фокус» or on a view shown over the piece, and concert mode has no strips (E-first-10).
            if !focusModel.focused && viewing == nil && FirstHints.onExample(piece) {
                FirstHintStrip(hints: FirstHints.shared, playing: player.state == .playing, selected: selectionModel.selection != nil,
                               insightsOpen: panels[.insights], text: text)
            }
            // «Знакомство» (v1.15), where the first hints leave the strip (they win while any is left), the same places.
            if !focusModel.focused && viewing == nil {
                PieceIntroStrip(intro: workspace.intro, hints: FirstHints.shared, onExample: FirstHints.onExample(piece), contents: contents,
                                selectionModel: selectionModel, text: text, mapOpening: dnaOpening, playWhole: { player.play(from: 0) },
                                openMap: openDna, select: { target in Task { await score.select(target) } })
            }
        }
        .animation(.easeOut(duration: 0.16), value: focusModel.focused)
    }

    /// «Инструмент»'s menu: the instrument, chosen and saved here (the key is the shelf's since v1.13, `shelfKey`).
    private var instrumentMenu: InstrumentMenu {
        InstrumentMenu(model: guitar, text: text, save: saveForGuitar) { [weak score] change in score?.chooseGuitar(change) }
    }

    /// «Ноты крупнее» in «Вид страницы»: the piece's step and how to set it; none on notes shown over the piece.
    private var largerNotesChoice: LargerNotesChoice? {
        largerNotes.answer.map { answer in
            LargerNotesChoice(answer: answer, laidForScreen: largerNotes.shown != nil) { [weak score] change in score?.chooseLargerNotes(by: change) }
        }
    }

    /// Under the top strip, over the page, what the player opened there: the recording heard and the chosen mode's options.
    @ViewBuilder var underStrip: some View {
        if !focusModel.focused && !concert {
            VStack(alignment: .trailing, spacing: CGFloat.ds("s-2")) {
                if let heard = PerformanceCapsule.sources(over: pieceUnder, own: sources, switchOn: sourcesOn) {
                    PerformanceCapsule(sources: heard, text: text)
                }
                // The chosen mode's options under the bar (#511 4.2, option B): the Pen's palette, Select's row.
                ModeOptions(score: score, text: text, hasVersions: hasVersions, penOn: penModel.penOn,
                            marksHidden: !marksModel.hiddenLayers.isDisjoint(with: MarksModel.layers))
            }
            .hungUnderTopStrip()
            .animation(.easeOut(duration: 0.16), value: penModel.penOn)
        }
    }

    /// The question about the whole piece from the bar's More: the assistant's panel opens on it (#582 item 17.1).
    private func askAboutPiece() {
        assistant.open(wholePiece: true, selection: selectionModel.selection)
    }

    /// The bottom shelf's content (`Strips`): the pill, which always shows (the playback model, v0.5.2, #479 item 22): it
    /// is where the music plays; with Undo and Redo, the key (v1.13), and the doors where they stand (v1.15, `doorsShown`).
    var bottomShelf: some View {
        Pill(player: player, selectionModel: selectionModel, focusModel: focusModel, draftModel: score.draftModel, text: text, passage: score.expandPassage, step: { focusModel.step($0) }, setPieceTempo: setPieceTempo,
             backTo: backToBar, back: { score.returnToPlayhead() }, rollOpen: panel(.roll), fretboard: guitar.shown != nil, assistantOpen: assistant.panelOpen,
             history: ShelfHistory(score: score, penModel: penModel, selectionModel: selectionModel, checkModel: checkModel, focusModel: focusModel, roll: roll, text: text),
             doors: doorsShown ? doors : nil, key: shelfKey) {
            workspace.assistantPressed()
        }
    }

    /// «Тональность» on the shelf (v1.13 plan item 1): where the key is offered (the piece's own notes; a draft's view and
    /// notes shown over the piece keep their own key, E-key-3), out of «Фокус», which «Инструмент» was not in either (E-key-18).
    private var shelfKey: KeyButton? {
        guard keyModel.offered, !focusModel.focused else { return nil }
        return KeyButton(model: keyModel, text: text, choose: { [weak score] semitones in score?.chooseKey(semitones) }, save: saveInKey)
    }

    /// The doors on the shelf (`SelectionActions`): «Своё» opens the shelf's key, the piece's door the map (`openDna`).
    private var doors: SelectionActions {
        SelectionActions(
            score: score, selectionModel: selectionModel, focusModel: focusModel, penModel: penModel, marksModel: marksModel, checkModel: checkModel, player: player,
            contents: contents, insights: insights, path: workspace.doorPath, intro: workspace.intro, text: text, insightsOpen: panel(.insights),
            toDraft: workspace.draftOwner(under: pieceUnder) == nil ? nil : { draftSheet = workspace.draftSheet() },
            viewOnly: viewing != nil, onGuitar: guitar.shown != nil, key: shelfKey, mapOpening: dnaOpening, openMap: openDna
        )
    }

    /// The bar the music plays in while the page is scrolled away from it (testing item 4), out of Expand: the shelf's chip
    /// back to the playing says it; nil while there is none.
    private var backToBar: Int? {
        guard let away = score.playheadAway, player.state != .stopped, !focusModel.focused else { return nil }
        return player.barNumber(at: away)
    }

    /// The piece tempo the player typed in the pill, kept with the piece (ScoreController.setPieceTempo).
    private func setPieceTempo(_ perMinute: Int?) {
        Task { [weak score] in await score?.setPieceTempo(perMinute) }
    }
}
