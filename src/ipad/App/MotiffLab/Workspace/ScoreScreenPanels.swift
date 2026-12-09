import SwiftUI

/// The sheets and drawers over the score (0018 sections 5 and 6): where the sheet over the right goes and what it holds
/// (Sources, Check, a draft's map or Insights), and the Contents drawer. Which of them is open is `PanelState`'s.
extension ScoreScreenContent {
    /// Where the Insights sheet is: none, beside the score on the right, or over the lower half.
    enum SheetPlace: Equatable {
        case none, side
        case bottom(CGFloat)

        var bottomHeight: CGFloat {
            if case .bottom(let height) = self { return height }
            return 0
        }
    }

    /// Where the sheet over the score goes: Insights, Check, Other versions and a draft's map (v1.1) beside the score in
    /// landscape and over the lower half in portrait, so the pills and toasts make way; Sources always as a panel over the lower half (#582 item 4), so it is plainly apart from
    /// the document and its view.
    func sheetPlace(landscape: Bool, height: CGFloat) -> SheetPlace {
        if panels[.versions] && sourcesOn { return .bottom(height / 2) }
        return panels.sheetOpen || mapOwner != nil ? (landscape ? .side : .bottom(height / 2)) : .none
    }

    /// The Sources of the piece a draft's view belongs to while the draft's map is open, in the sheet's place (v1.1);
    /// nil while it is closed or on any screen that is no draft's.
    var mapOwner: SourcesController? {
        piece.draft != nil && draftMap?.wrappedValue != nil ? pieceUnder : nil
    }

    /// What the sheet over the right holds: Sources, Check, a draft's map (v1.1, DraftMap.swift), or Insights.
    @ViewBuilder private func sheetContent() -> some View {
        if panels[.versions] && sourcesOn {
            sourcesSheet
        } else if panels[.check] {
            CheckDrawer(
                score: score, checkModel: checkModel, selectionModel: selectionModel, text: text, close: { change(.close(.check)) }, marking: viewing == nil,
                marksReading: MarkedReadingCheck(reading: workspace.markedReading, checkModel: checkModel, sources: sources, text: text),
                back: panels.fromMore.contains(.check) ? (label: text["bar.more"], action: { backToMore(.check) }) : nil
            )
        } else if !panels.sheetOpen, let owner = mapOwner, let draft = piece.draft {
            DraftMap(score: score, seams: score.seamsModel, techniques: score.draftModel, draft: draft, owner: owner, text: text, reopen: reopen)
        } else {
            InsightsSheet(
                insights: insights, selectionModel: selectionModel, player: player, range: variationRange, text: text,
                reattach: piece.shownOnly ? nil : { score.reattachPhrases() },
                trials: guitar.offered && guitar.draft == nil && guitar.shown != nil ? AnyView(GuitarTrialsRow(score: score, guitar: guitar, text: text)) : nil,
                howToPlay: howToPlay,
                tryFirst: AnyView(TryFirstRows(insights: insights, text: text, actions: tryFirst)),
                tryFirstTop: AnyView(TryFirstTop(closed: score.closedNotes, text: text, actions: tryFirst)),
                keyNote: keyModel.factsNote(text)
            ) { change(.close(.insights)) }
        }
    }

    /// What the rows of Insights' «Как сыграть» do on the score (v1.15 plan item 2): a hand alone looped over the
    /// selection where the hands can be told apart, «Аппликатура» on the piano's notes, the loop speeding up from the
    /// ramp's start (v1.13's numbers, as Цикл's menu keeps them), over the selection or a place of «Где трудно» selected
    /// (v1.16), Focus with the roll. Each changes the player's hands, loop, pace and transport, the selection, or the panels,
    /// as the control it stands for does.
    var howToPlay: HowToPlay.Actions {
        HowToPlay.Actions(
            hear: player.handsHeld.canSeparate ? { right in
                player.hands = right ? .right : .left
                score.playSelection(looped: true, on: player)
            } : nil,
            fingering: guitar.shown == nil ? { score.suggestFingering() } : nil,
            guitar: guitar.shown != nil,
            slowly: (words: player.tempo.rampNumbers.words(text), start: playSlowly), // E-howto-3: the ramp's own numbers
            slowlyAt: slowlyAt, // E-howto-7: the place selected, as the map's «Медленно»
            keyboard: {
                // Not `expandRoll()`: entered from Insights, Focus's way back reads «ноты», not «ролл» (E-howto).
                score.focusModel.showAsRoll(true)
                score.focusModel.enter()
            }
        )
    }

    /// What the rows of «Сам» do on the score (v1.18): the selection or a hand looped as «Как сыграть» plays them, the
    /// loop speeding up, the notes opened (the door passed, `DoorPath`) and closed again by `ClosedNotes`, the Pen's amber
    /// colour bars for «Здесь было иначе», the roll's drawer for «В ролле». Each changes what the control it stands for does.
    var tryFirst: TryFirstRows.Actions {
        let selection = selectionModel.selection
        return TryFirstRows.Actions(
            closed: score.closedNotes, memory: workspace.tryFirstMemory,
            whole: {
                if player.handsHeld.canSeparate { player.hands = .both }
                score.playSelection(looped: true, on: player)
            },
            hear: howToPlay.hear, slowly: playSlowly,
            openNotes: {
                score.closedNotes.open()
                workspace.doorPath.open(.tryFirst)
            },
            closeAgain: { if let selection { score.closedNotes.close(selection, hands: score.closedNotes.hands) } },
            markDifferent: {
                penModel.chooseFromPalette(.colour)
                penModel.chooseFromPalette(barColour: .amber)
            },
            showRoll: { change(.open(.roll)) },
            long: selection.map { $0.lastBar - $0.firstBar + 1 > TryFirst.longBars } ?? false
        )
    }

    /// «Медленно» (v1.15, «Как сыграть» and the map's places of work): the selection looped speeding up from the ramp's start
    /// (v1.13's numbers, as Цикл's menu keeps them). Changes the player's selection, Цикл, pace and transport.
    func playSlowly() {
        player.hold(selection: score.focusModel.playRange?.range)
        player.startRamp()
        score.playSelection(looped: true, on: player)
    }

    /// The sheet over the right where it goes: beside the score between the strips, or over the lower half of the room
    /// between them, on the bottom shelf.
    @ViewBuilder func sideSheet(_ sheet: SheetPlace) -> some View {
        switch sheet {
        case .none:
            EmptyView()
        case .side:
            sheetContent()
                .clipShape(RoundedRectangle(cornerRadius: CGFloat.ds("r-l")))
                .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-l")).strokeBorder(Color.ds("hairline")))
                .dsShadow("shadow-sheet")
                .frame(width: ScoreScreen.sheetWidth)
                .padding([.top, .trailing, .bottom], CGFloat.ds("s-3"))
                .transition(.move(edge: .trailing).combined(with: .opacity))
        case .bottom(let height):
            sheetContent()
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: CGFloat.ds("r-l"), topTrailingRadius: CGFloat.ds("r-l")))
                .dsShadow("shadow-sheet")
                .frame(height: height)
                .padding(.horizontal, CGFloat.ds("s-3"))
                .transition(.move(edge: .bottom))
        }
    }

    /// The piece's memo atop the Contents (v1.15 plan item 3) once its map is read; «Вся карта» opens the map.
    @ViewBuilder var contentsMemo: some View {
        if let map = contents.map { // E-memo-1: nothing until the map is read
            PieceMemoView(memo: PieceMemo(map: map, text: text, guitar: guitar.shown != nil), text: text, openMap: openMapFromContents)
        }
    }

    /// The Contents drawer where it goes: over the left of the page in landscape, from the bottom shelf in portrait.
    @ViewBuilder func contentsDrawer(_ place: SheetPlace) -> some View {
        switch place {
        case .none:
            EmptyView()
        case .side:
            ContentsDrawer(contents: contents, score: score, selectionModel: selectionModel, text: text, memo: contentsMemo) { change(.close(.contents)) }
                .clipShape(RoundedRectangle(cornerRadius: CGFloat.ds("r-l")))
                .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-l")).strokeBorder(Color.ds("hairline")))
                .dsShadow("shadow-sheet")
                .frame(width: ScoreScreen.contentsWidth)
                .padding([.top, .leading, .bottom], CGFloat.ds("s-3"))
                .transition(.move(edge: .leading).combined(with: .opacity))
        case .bottom(let height):
            VStack {
                Spacer(minLength: 0)
                ContentsDrawer(contents: contents, score: score, selectionModel: selectionModel, text: text, memo: contentsMemo) { change(.close(.contents)) }
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: CGFloat.ds("r-l"), topTrailingRadius: CGFloat.ds("r-l")))
                    .dsShadow("shadow-sheet")
                    .frame(height: height)
                    .padding(.horizontal, CGFloat.ds("s-3"))
            }
            .transition(.move(edge: .bottom))
        }
    }
}

extension PanelState {
    /// A panel as a binding for the body that read this value (a sheet's or popover's `isPresented`, a toggle): what it sets
    /// goes through `change`.
    func binding(_ panel: Panel, change: @escaping (Intent) -> Void) -> Binding<Bool> {
        Binding(get: { self[panel] }, set: { change($0 ? .open(panel) : .close(panel)) })
    }
}
