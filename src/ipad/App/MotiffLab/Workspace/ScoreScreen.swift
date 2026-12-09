import Combine
import SwiftUI

/// A piece's score (0018 section 2, design/kit/screens/s2_score_page.png): A4 pages in one column in portrait and two to a
/// row in landscape, with the pencil marks on them (0019 section 2.2). Verovio's SVG is in one web view that runs the web
/// app's score modules (ScoreController, Web/score.html). «Пюпитр» (spec score-reading §3, v1.7 e-1): two opaque strips at
/// the screen's edges and the page exactly between them, nothing lying on it: the top strip with the way back, the title,
/// the pages in view and the actions, the bottom shelf with play, the tempo and the metronome. What the player opens
/// (the menu over the selection, cards, sheets, the roll's drawer) stands between the strips. Colours come from the design
/// kit's tokens, Daylight or Night with the iPad's appearance. In phrase focus (0018 section 4) the selection lifts into a card across the screen with the
/// page dimmed behind it, previous and next on the card's edges, and the bar becomes the focus bar. The piano roll opens
/// in a drawer from the bottom (section 4), Insights in a sheet over the right third in landscape or the lower half in
/// portrait (section 6), and the Contents, the player's bookmarks and the pages, in a drawer over the left of the page in
/// landscape or the lower half in portrait (section 5); one of the three at a time.
struct ScoreScreen: View {
    let piece: OpenPiece
    /// Opens the piece's other view in its place, for PDF | Notes (0023); nil where the library has none.
    var switchView: ((Landing) async -> Void)? = nil
    /// The tag of a view of the switch shown on its own over the piece (version 0.6): other Notes, from a copy never
    /// saved; nil for the piece itself.
    var viewing: String? = nil
    /// Opens the piece's project file again in this screen's place, at a place in the music (version 0.6: «Сделать
    /// рабочими» and the Sources toast's Undo); nil where the library has none.
    var reopen: ((Landing) async -> Void)? = nil
    /// Opens another project file in this screen's place (v1.2, collage: «Открыть» on the toast of a fragment added to
    /// another piece's draft); on a view shown over the piece, the piece under it does. Nil where there is no way.
    var openFile: ((URL, Landing) async -> Void)? = nil
    /// The screen's controllers and its panels (ScoreWorkspace): made once, as the screen first appears, and gone with it.
    @StateObject private var workspace: ScoreWorkspace

    /// The Insights sheet's width beside the score in landscape (ds.css `.sheet`).
    static let sheetWidth: CGFloat = 380
    /// The Contents drawer's width over the left of the page in landscape (ds.css `.sheet.left`).
    static let contentsWidth: CGFloat = 320
    /// A card that opens over the score at a tap (the settings, a draft's приём).
    static let popoverWidth: CGFloat = 340

    /// The piece's screen, its originals known from the piece's opening (#495 BUG-02).
    /// `assistant` is the one of a screen that outlasts this one (a draft's, `ShownDraftScreen`); nil, it is the screen's own.
    init(
        piece: OpenPiece, switchView: ((Landing) async -> Void)? = nil, viewing: String? = nil, reopen: ((Landing) async -> Void)? = nil,
        openFile: ((URL, Landing) async -> Void)? = nil, assistant: AssistantController? = nil
    ) {
        self.piece = piece
        self.switchView = switchView
        self.viewing = viewing
        self.reopen = reopen
        self.openFile = openFile
        _workspace = StateObject(wrappedValue: ScoreWorkspace(piece: piece, viewing: viewing, assistant: assistant))
    }

    var body: some View {
        ScoreScreenContent(piece: piece, switchView: switchView, viewing: viewing, reopen: reopen, openFile: openFile, workspace: workspace)
    }
}

/// What the score's screen shows: the score and everything over it, and the reactions between the workspace's controllers.
/// It observes each controller itself, as the screen did while it owned them, so it is drawn again exactly when it was.
/// Its parts by concern are extensions beside it, each in its own file: the bars at the top and the transport at the
/// bottom (`ScoreScreenBars`), the sheets and drawers (`ScoreScreenPanels`), the roll's drawer (`ScoreScreenRoll`), the
/// views of the switch and Sources (`ScoreScreenSources`), and the covers and reactions (`ScoreScreenReactions`). This file
/// lays out the layers and holds what the view shows.
struct ScoreScreenContent: View {
    let piece: OpenPiece
    let switchView: ((Landing) async -> Void)?
    let viewing: String?
    let reopen: ((Landing) async -> Void)?
    let openFile: ((URL, Landing) async -> Void)?
    let text = UIText.current
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.scenePhase) var scenePhase
    @Environment(\.dismiss) var dismiss
    /// The piece under this screen when it is shown over it: its recording is heard under this bar.
    @Environment(\.heardOver) var pieceUnder
    @EnvironmentObject var account: Account
    @EnvironmentObject var settings: DeviceSettings
    @ObservedObject var workspace: ScoreWorkspace
    @ObservedObject var player: Player
    @ObservedObject var score: ScoreController
    @ObservedObject var roll: RollController
    @ObservedObject var insights: InsightsController
    @ObservedObject var assistant: AssistantController
    /// The roll drawer's share of the room between the strips in landscape (true) and portrait, as the player left it with
    /// its handle (RollDrawerHeight, #511 section 7.1), and the share while the handle is dragged.
    @State var drawerShares: [Bool: CGFloat] = [true: RollDrawerHeight.saved(landscape: true), false: RollDrawerHeight.saved(landscape: false)]
    @State var drawerDrag: CGFloat?
    @ObservedObject var contents: ContentsController
    /// «Карта пьесы» (Piece DNA until v1.15; 0018 section 11, testing item 22), from the shelf's piece door or the Contents'
    /// memo: the map of the whole piece over the score; nil when closed.
    @State var dna: DnaMap?
    /// Where the Reference opens when an answer's link or action opened it (`answerAction`); nil as it opens by itself.
    @State var referenceStart: ReferenceStart?
    /// Piece DNA's map is being worked out by music-core (E-dna-1).
    @State var dnaOpening = false
    @ObservedObject var originals: OriginalsController
    @ObservedObject var sources: SourcesController
    /// The other versions, which the score's marker and Sources show.
    @ObservedObject var sourcesModel: SourcesModel
    /// The selection and Expand, which the score's menu, pill, bars, reactions and assistant show.
    @ObservedObject var selectionModel: SelectionModel
    @ObservedObject var focusModel: FocusModel
    @ObservedObject var penModel: PenModel
    @ObservedObject var marksModel: MarksModel
    @ObservedObject var checkModel: CheckModel
    /// «Вид страницы», this iPad's for every piece (PageViewModel), and the piece's own «Ноты крупнее» (LargerNotesModel).
    @ObservedObject var pageViews: PageViewModel
    @ObservedObject var largerNotes: LargerNotesModel
    /// «Инструмент»: the piece's choice of the piano or the guitar and the guitar version shown (v1.9 и-1).
    @ObservedObject var guitar: GuitarViewModel
    /// Piano fingering: the suggestion's card and the pad (v1.10, ScoreFingering.swift).
    @ObservedObject var fingering: FingeringModel
    /// «Моя рука» as this iPad keeps it (Settings): an open suggestion follows a change.
    @AppStorage(HandSize.key) private var handKept = HandSize.medium.rawValue
    /// «Тональность»: the key the piece's notes show and sound in (v1.10).
    @ObservedObject var keyModel: KeyViewModel
    /// A view of the switch shown over the score: another PDF or photos as they are, other Notes, or a draft; nil while
    /// none is.
    @State var shownView: ShownView?
    /// The «В черновик» sheet for the selection (v1.1); nil while it is not open.
    @State var draftSheet: DraftSheetRequest?
    /// The draft just made there (v1.14; with «С ассистентом · Pro», `assisting`, v1.5 d-11), whose view opens once the
    /// sheet has gone.
    @State var madeDraft: (id: String, assisting: Bool)?
    /// A draft's map, open or not, kept by the draft's screen (`ShownDraftScreen`); nil on any other screen.
    @Environment(\.draftMap) var draftMap
    /// The switch of the piece these Notes are shown over (1.7.1); nil on the piece itself.
    @Environment(\.shownSwitch) var underSwitch

    init(piece: OpenPiece, switchView: ((Landing) async -> Void)?, viewing: String?, reopen: ((Landing) async -> Void)?, openFile: ((URL, Landing) async -> Void)?, workspace: ScoreWorkspace) {
        self.piece = piece
        self.switchView = switchView
        self.viewing = viewing
        self.reopen = reopen
        self.openFile = openFile
        _workspace = ObservedObject(wrappedValue: workspace)
        _player = ObservedObject(wrappedValue: workspace.player)
        _score = ObservedObject(wrappedValue: workspace.score)
        _roll = ObservedObject(wrappedValue: workspace.roll)
        _insights = ObservedObject(wrappedValue: workspace.insights)
        _assistant = ObservedObject(wrappedValue: workspace.assistant)
        _contents = ObservedObject(wrappedValue: workspace.contents)
        _originals = ObservedObject(wrappedValue: workspace.originals)
        _sources = ObservedObject(wrappedValue: workspace.sources)
        _sourcesModel = ObservedObject(wrappedValue: workspace.score.sourcesModel)
        _selectionModel = ObservedObject(wrappedValue: workspace.score.selectionModel)
        _focusModel = ObservedObject(wrappedValue: workspace.score.focusModel)
        _penModel = ObservedObject(wrappedValue: workspace.score.penModel)
        _marksModel = ObservedObject(wrappedValue: workspace.score.marksModel)
        _checkModel = ObservedObject(wrappedValue: workspace.score.checkModel)
        _pageViews = ObservedObject(wrappedValue: PageViewModel.shared)
        _largerNotes = ObservedObject(wrappedValue: workspace.score.largerNotes)
        _guitar = ObservedObject(wrappedValue: workspace.score.guitar)
        _fingering = ObservedObject(wrappedValue: workspace.score.fingering)
        _keyModel = ObservedObject(wrappedValue: workspace.score.keyModel)
    }

    /// Which panels are open (ScoreWorkspace.panels), as this body reads them.
    var panels: PanelState { workspace.panels }
    /// Whether the piece has other versions: the layers lists offer their marks (MarksModel.pieceExtra).
    var hasVersions: Bool { !sourcesModel.versions.entries.isEmpty }
    /// Concert mode on this piece (spec score-reading §5, PageViewModel.concertShown): only the pages and the player's marks.
    var concert: Bool { pageViews.concertShown }

    var body: some View {
        // The strips and the page between them (`Strips`); what the player opens over the page, drawers and sheets, takes
        // its share of the room, never of the strips.
        Strips(bare: concert) { barWidth, landscape in
            topStrip(barWidth: barWidth, landscape: landscape)
        } room: { room, landscape in
            let kept = drawerShare(landscape) * room.height
            page(
                drawer: panels[.roll] ? (drawerDrag.map { $0 * room.height } ?? kept) : 0,
                inset: panels[.roll] ? kept : 0,
                room: room, landscape: landscape,
                sheet: sheetPlace(landscape: landscape, height: room.height),
                contentsPlace: panels[.contents] ? (landscape ? .side : .bottom(room.height / 2)) : .none
            )
            .accessibilityHidden(concert)
            .overlay {
                if concert {
                    ConcertCover(
                        turning: pageViews.settings.turning, pages: { [weak score] in score?.webView.scrollView },
                        turn: { [weak score] by in score?.turn(by) }, focus: { [weak score] in score?.focusPage() }
                    ) { [pageViews] in
                        pageViews.leaveConcert()
                    }
                }
            }
        } shelf: {
            bottomShelf
        }
        .environmentObject(assistant)
        // The one chord card, where the Assistant's answers name a chord (the Assistant links).
        .environment(\.chordCard, ChordCard(card: { [text] chord in AnyView(ChordGlance(chord: chord, text: text)) }))
        // Concert mode on, or the screen opened in it: nothing plays, and what the player opened goes (E-concert-1).
        .onChange(of: concert, initial: true) { _, on in
            workspace.concertChanged(on)
            if on { draftMap?.wrappedValue = nil }
        }
        // The guitar version on the page sounds with the guitar, the piano's notes with the piano (v1.9 и-1); the guitar's
        // Pro part follows the account's plan, the same as scanning's (the version plan's decision 2).
        .onChange(of: guitar.sounding, initial: true) { _, play in workspace.guitarSounds(play) }
        // The key shown (v1.10): the player and the roll take the notes moved, from where they are.
        .onChange(of: keyModel.shown, initial: true) { _, semitones in workspace.keyShown(semitones) }
        .onChange(of: account.allows(.scan), initial: true) { _, pro in score.allowGuitar(pro: pro) }
        // «Моя рука» changed in Settings: an open fingering suggestion is worked out again for it (v1.10).
        .onChange(of: handKept) { score.handChanged() }
        // One thing at a time on the right: the assistant's panel or the Insights, Check and Other versions sheet.
        .onChange(of: assistant.panelOpen) { _, open in workspace.assistantPanelChanged(open) }
        .onChange(of: panels.sheetOpen) { _, open in
            workspace.sheetChanged(open)
            if open { draftMap?.wrappedValue = nil }
        }
        .onChange(of: draftMap?.wrappedValue) { _, open in
            if open != nil { workspace.draftMapOpened() }
        }
        // The shelf's speed is the recording's too while the notes show (v1.7.1): a recording heard over them slows down
        // with the notes; on another view it is heard as recorded.
        .onReceive(player.tempo.$percent.removeDuplicates()) { RecordingListening.shared.hear(atPercent: $0) }
        .onDisappear { RecordingListening.shared.hear(atPercent: 100) }
    }

    /// What loops while a variation is heard: what play takes for the selection, on to the variation's end.
    var variationRange: Range<Double>? {
        guard let range = focusModel.playRange?.range else { return nil }
        return range.lowerBound..<max(range.upperBound, insights.trial?.end ?? 0)
    }

    /// ‹ More (ScoreWorkspace.backToMore): the place opened from More goes, and More opens again once it has.
    func backToMore(_ panel: PanelState.Panel) {
        workspace.backToMore(panel)
    }

    /// What an action asks of the panels (ScoreWorkspace.change): only what it writes. The rules follow in the reactions.
    func change(_ intent: PanelState.Intent) {
        workspace.change(intent)
    }

    /// A panel for a sheet's or popover's `isPresented` or a toggle, as this body reads it: what is set goes through `change`.
    func panel(_ panel: PanelState.Panel) -> Binding<Bool> {
        panels.binding(panel, change: change)
    }

    /// Whether the doors stand on the shelf (v1.15, `SelectionActions`), a selection's or with none the piece's: outside
    /// Expand, the roll's drawer closed (whose head has the selection's own tools), not in concert mode.
    var doorsShown: Bool {
        !focusModel.focused && !panels[.roll] && !concert
    }

    /// Whether the selection's doors are on the shelf, and its cards may open at it: a selection, where the doors stand.
    var selectionActionsShown: Bool {
        selectionModel.selection != nil && doorsShown
    }

    /// Where a toast over the foot of the page stands: a gap over whatever covers the foot (a drawer, a sheet from the
    /// bottom; 0 for nothing), so above the bottom shelf at least. Nothing else floats there: the chip back to the playing
    /// is the shelf's (E-score-7).
    private static func footBottom(covered: CGFloat) -> CGFloat {
        covered + CGFloat.ds("s-3")
    }

    /// How far the toasts keep from the right: beside a sheet at the side, else beside the assistant's panel (`side`, its
    /// width and a gap, or 0).
    private static func footTrailing(sheet: SheetPlace, side: CGFloat) -> CGFloat {
        sheet == .side ? ScoreScreen.sheetWidth + CGFloat.ds("s-3") : side
    }

    /// The score between the strips and everything the player opens over it; `room` is the space between the strips.
    private func layers(drawer: CGFloat, room: CGSize, landscape: Bool, sheet: SheetPlace, contentsPlace: SheetPlace, covered: CGFloat) -> some View {
        let gap = CGFloat.ds("s-3")
        let footBottom = Self.footBottom(covered: covered)
        // The full assistant's panel sits beside the score, which keeps the rest of the width (#582 item 17.1).
        let side = assistant.panelOpen ? ScoreScreen.assistantWidth(landscape: landscape) + gap : 0
        let footTrailing = Self.footTrailing(sheet: sheet, side: side)
        let footLeading: CGFloat = contentsPlace == .side ? ScoreScreen.contentsWidth + gap : 0
        // What a drawer or a sheet at the bottom covers: a card at a mark opens where it shows whole between the top strip
        // and it (v1.4 a-1), as the selection's toast keeps above it.
        let controls = EdgeInsets(top: 0, leading: 0, bottom: footBottom, trailing: 0)
        let pagesTurn = pageViews.settings.turning == .pages && !focusModel.focused
        return ScoreWebView(score: score, piece: piece, dark: colorScheme == .dark)
            // Back from the PDF, the page as the player left it until the live page lands in its place (v1.12).
            .overlay { NotesPictureView(picture: score.picture, dark: colorScheme == .dark) }
            // «По страницам»: VoiceOver turns the pages with the page's actions (keys and pedals: TurningWebView).
            .accessibilityActions {
                if pagesTurn {
                    Button(text["pageView.next"]) { score.turn(1) }
                    Button(text["pageView.previous"]) { score.turn(-1) }
                }
            }
            // Back from a field, the page takes the keys and the pedals again (ScorePaging.focusPage).
            .onReceive(Typing.shared.$focus.map(\.editing).removeDuplicates()) { editing in
                if !editing { score.focusPage() }
            }
            // The page is told «Вид страницы» for the screen's shape as it opens and as either changes (a turn of the iPad).
            .onChange(of: pageViews.settings.shown(landscape: landscape), initial: true) { _, view in score.showPageView(view) }
            // «Ноты крупнее» lays the notes out for the screen's orientation, looked at again as the room changes size
            // (ScoreLargerNotes.swift).
            .onChange(of: room, initial: true) { score.screenShaped() }
            // While a field has the keyboard, a press on the score only puts it away (TypingFocus, v0.6.4).
            .padding(.trailing, side).overlay { TypingShield() }
            .overlay(alignment: .topLeading) { selectionCard }
            // Put away, the menu forgets where the player dragged it (#582 item 7).
            .onChange(of: selectionActionsShown) { _, open in workspace.selectionMenuChanged(open) }
            // Concert mode shows no card and no toast over the pages (spec §5).
            .overlay(alignment: .topLeading) { if !concert { cardAtMark(covered: controls) } }
            .overlay(alignment: .bottom) {
                if !concert { toasts(insets: EdgeInsets(top: 0, leading: footLeading, bottom: footBottom, trailing: footTrailing)) }
            }
            .overlay {
                // The phrase as a roll over the card (testing item 12); the drawer's roll moves here, so it shows once the drawer is gone.
                if workspace.rollPlace == .focus {
                    FocusRollCard(roll: roll, score: score, text: text)
                }
            }
            .background(Color.ds("desk"))
            .overlay(alignment: .topTrailing) { underStrip }
            .overlay(alignment: .bottom) { rollDrawer(height: drawer, room: room, landscape: landscape) }
            .overlay(alignment: .bottomTrailing) { sideSheet(sheet) }
            .overlay(alignment: .topLeading) { contentsDrawer(contentsPlace) }
            .animation(.easeOut(duration: 0.2), value: panels[.roll])
            .animation(.easeOut(duration: 0.2), value: panels[.insights])
            .animation(.easeOut(duration: 0.2), value: panels[.contents])
            .ignoresSafeArea(.keyboard)
    }

    /// The card the selection's actions open at the selection, where the page places it (the web app's menuPlace); nothing
    /// while none is open (`SelectionCard`). While the roll's drawer is open it gives way to the drawer's head (#338).
    @ViewBuilder private var selectionCard: some View {
        if selectionActionsShown, let place = selectionModel.menuPlace {
            SelectionCard(score: score, selectionModel: selectionModel, marksModel: marksModel, contents: contents, text: text, fingering: fingering, act: answerAction)
                .modifier(MenuDrag(score: score))
                .offset(x: place.x, y: place.y)
        }
    }

    /// The card at a mark tapped, under it, between the top strip and what covers the bottom (`covered`).
    @ViewBuilder private func cardAtMark(covered controls: EdgeInsets) -> some View {
        // A version's marker tapped (testing item 33): the popover at it, as every card at a mark (v1.4 a-1); a tap
        // elsewhere puts it away.
        if let pick = sourcesModel.markerPick, !focusModel.focused {
            DraftCardAtMark(at: CGPoint(x: pick.left, y: pick.bottom), mark: score.markHeight, covered: controls, close: { sourcesModel.pickMarker(nil) }) {
                MarkerPopover(sourcesModel: sourcesModel, text: text, pick: pick)
            }
        } else if let pick = score.phraseMenu, let unit = selectionModel.phrases?.unit(pick.number), !focusModel.focused {
            // A phrase's number held (v1.2): its mark's menu under it (ScorePhraseEdits.swift).
            DraftCardAtMark(at: pick.at, mark: score.markHeight, covered: controls, close: { score.closePhraseMenu() }) {
                PhraseMarkMenu(score: score, unit: unit, first: unit.number == selectionModel.phrases?.units.first?.number, text: text)
            }
        } else if let card = guitar.card, !focusModel.focused {
            // A guitar version's tablature note or chord name tapped (v1.9 и-3): its card under it (GuitarCards.swift).
            DraftCardAtMark(at: card.at, mark: score.markHeight, covered: controls, close: { guitar.closeCard() }) {
                GuitarCardContent(card: card, bar: card.onset.flatMap { player.barNumber(at: $0) }, pro: guitar.pro, text: text, place: guitarPlacing)
            }
        } else if let pad = fingering.pad, !focusModel.focused {
            // A digit of the fingering or a notehead tapped (v1.10): the 1–5 pad under it (FingeringCard.swift).
            DraftCardAtMark(at: pad.at, mark: score.markHeight, covered: controls, close: { fingering.closePad() }) {
                FingerPad(pad: pad, text: text) { score.chooseOnPad($0) }
            }
        } else if let draft = piece.draft, let owner = pieceUnder, !focusModel.focused {
            // A draft's приём number or seam's diamond tapped (v1.1): its card under it (DraftSeamCard.swift).
            DraftViewCards(score: score, seams: score.seamsModel, anchors: score.anchorsModel, player: player, owner: owner, draft: draft, text: text, covered: controls, reopen: reopen)
        }
    }

    /// What was just done in the Sources sheet, else the selection's toasts, over the foot of the page (`insets`), between
    /// the strips above the shelf, and beside a sheet.
    @ViewBuilder private func toasts(insets: EdgeInsets) -> some View {
        // What was just done in the Sources sheet, with Undo where it can be undone (version 0.6); beside the sheet.
        if let toast = sources.toast, sourcesOn {
            SourcesToastView(sources: sources, toast: toast, text: text)
                .padding(.bottom, insets.bottom)
                .padding(.trailing, insets.trailing)
                .transition(.opacity)
        } else {
            // «Выделение снято · Вернуть» and the hint to hold (#511 11), with ⌘Z and ⇧⌘Z.
            // Over it, the toast of an edit of the phrases with its Undo or Redo (v1.2, ScorePhraseEdits.swift).
            VStack(spacing: CGFloat.ds("s-2")) {
                toastsOverSelection
                SelectionToastView(score: score, selectionModel: selectionModel, focused: focusModel.focused, text: text)
            }
            .padding(insets)
        }
    }

    /// `drawer` is the roll drawer's height as shown, following its handle while dragged; `inset`, the height it was left at,
    /// is the room the page keeps under its last page, so the score is not laid out again on every move of the handle.
    private func page(drawer: CGFloat, inset: CGFloat, room: CGSize, landscape: Bool, sheet: SheetPlace, contentsPlace: SheetPlace) -> some View {
        // The chain is cut into parts so the compiler type-checks each on its own.
        let covered = max(drawer, sheet.bottomHeight, contentsPlace.bottomHeight)
        let laid = layers(drawer: drawer, room: room, landscape: landscape, sheet: sheet, contentsPlace: contentsPlace, covered: covered)
            .overlay(alignment: .bottomTrailing) {
                // The full assistant beside the score, which layers narrowed for it (#582 item 17.1).
                if assistant.panelOpen {
                    AssistantSide(assistant: assistant, text: text, selection: selectionModel.selection, label: score.askLabel, landscape: landscape, drawer: drawer, ask: askAssistant, act: answerAction)
                }
            }
            .overlay(alignment: .bottom) {
                // A step just taken on a draft's view, with its Undo (v1.1), where the Sources toast stands, beside the map.
                if piece.draft != nil, let owner = pieceUnder, !concert {
                    DraftStepToast(owner: owner, score: score, text: text, reopen: reopen) { if let underSwitch { underSwitch.close() } else { dismiss() } }
                        .padding(.bottom, Self.footBottom(covered: covered))
                        .padding(.trailing, Self.footTrailing(sheet: sheet, side: 0))
                }
            }
        // The room the page keeps under its last page for what covers its foot (the drawer at the height it was left at).
        let underLast = max(inset, sheet.bottomHeight, contentsPlace.bottomHeight)
        return following(sourcing(checking(watching(wired(laid), covered: underLast, contentsSide: contentsPlace == .side))))
    }

    /// A question to the full assistant about what it looks at now: the selection, or the whole piece.
    private func askAssistant(_ question: String) {
        let whole = assistant.scope.isWholePiece(selectionModel.selection)
        let ask = AssistantAsk(
            piece: piece.id, selection: selectionModel.selection, wholePiece: whole, scope: whole ? text["ask.wholePiece"] : score.askLabel ?? "",
            language: text.language, role: AssistantSide.role(settings), relay: account.assistant
        )
        Task { await assistant.ask(question, about: ask) }
    }
}
