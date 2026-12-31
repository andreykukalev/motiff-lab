import SwiftUI

/// What is told on the line of the whole piece, close over the shelf, one message at a time (kit rules, «Сообщение»; canvas NE-20):
/// words in the line's own height, to the right of «Стр. | Фразы», so no note is under them (E-notice-2): what the session tells for
/// the kit's 4 s, with the way back, on a line cleared of the map; else what lasts (`Lasting`), with the map beside it; else the
/// app's observation (PolkaObservationOnLine). While the panels are away what is told stands on the clean paper's foot instead
/// (PolkaAwayFoot). The page draws none of these, so none engraves the notes again.
struct PolkaPieceLine: View {
    /// What tells of a state and stays as long as it.
    enum Lasting: Equatable {
        /// «Перенести» waits for a tap on a label's new bar (NE-17), with the way to leave it where it is.
        case moving
        /// The notes zoomed by a pinch, how far, with the way back to their size (B-104; kit rules, «У каждого жеста есть
        /// видимая альтернатива кнопкой»).
        case zoomed(String)
        /// That the notes' sound is still loading (B-14).
        case soundLoading
        /// The trace of the work shows (brief 7.34): what it is and how it goes.
        case trace
        /// A label's walk holds the place: its ways on (PolkaLabelWalkLine).
        case walk
    }

    /// Which states there are to tell of.
    struct States {
        var moving = false
        var zoomed: String?
        var loading = false
        var trace = false
        var walk = false
    }

    /// What the line is of: the notes, the pencil's row in its place, the window «Падающие ноты», or the notes' PDF.
    enum Under {
        case notes, row, window, pdf
    }

    /// The one that shows of what lasts. Over the pencil's row it would lie on the notes: only the zoom's and a label's move, whose buttons have
    /// no other place; over a PDF and in the window none, all being the notes'.
    nonisolated static func lasting(_ under: Under, _ states: States) -> Lasting? {
        if under == .pdf || under == .window { return nil }
        if states.moving { return .moving }
        if let zoomed = states.zoomed { return .zoomed(zoomed) }
        if under == .row { return nil }
        if states.walk { return .walk }
        return states.loading ? .soundLoading : states.trace ? .trace : nil
    }

    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var told: PolkaTold
    @ObservedObject var trace: PolkaWorkTrace
    @ObservedObject var labels: PolkaPieceLabelsModel
    /// Observed for whether a label's new place is asked for.
    @ObservedObject var signs: LabelSignsModel
    /// Observed for whether «Стр. | Фразы» stands at the line's start.
    @ObservedObject var leafing: PolkaPieceLeafing
    /// Observed for whether a label's walk still holds the place.
    @ObservedObject var selection: SelectionModel
    @StateObject private var zoom: PolkaZoomWatch
    let under: Under
    /// The library's labels, for a label's walk; nil with no library behind.
    let links: PolkaLabelLinks?
    /// The place's popover stands over the middle of the shelf: what stands on the line ends before it.
    let besidePopover: Bool
    /// «Метка приёма» is open: what is told of the labels stands in it (PolkaPieceLabelPicker).
    let labelling: Bool
    /// What «Открыть ноты» does, and the PDF's stylus over it (PolkaPieceTells).
    let openNotes: () -> Void
    let pdfSteps: (any StepsKeeper)?
    @Environment(\.polkaPanelsAway) private var away

    init(session: PolkaPieceSession, under: Under, links: PolkaLabelLinks? = nil, besidePopover: Bool = false, labelling: Bool = false, openNotes: @escaping () -> Void = {},
         pdfSteps: (any StepsKeeper)? = nil) {
        self.session = session
        told = session.told
        trace = session.tools.trace
        labels = session.labels
        signs = session.score.labelSigns
        leafing = session.phrases.leafing
        selection = session.score.selectionModel
        _zoom = StateObject(wrappedValue: PolkaZoomWatch(score: session.score))
        self.under = under
        self.links = links
        self.besidePopover = besidePopover
        self.labelling = labelling
        self.openNotes = openNotes
        self.pdfSteps = pdfSteps
    }

    private var text: UIText { session.text }

    var body: some View {
        let lasting = Self.lasting(under, states)
        if !away {
            if let notice = told.notice {
                if !(labelling && notice.ofLabels) {
                    PolkaOnLine(start: start, popover: besidePopover ? PolkaPlacePanel.popoverReach : nil, clears: under != .row && PolkaNotice.shownFor != nil) {
                        PolkaPieceTells(session: session, openNotes: openNotes, pdfSteps: pdfSteps)
                    }
                }
            } else if let lasting {
                PolkaOnLine(start: start, popover: besidePopover ? PolkaPlacePanel.popoverReach : nil, clears: lasting == .walk) { notice(lasting) }
            } else if under == .notes, !besidePopover {
                PolkaObservationOnLine(session: session, start: start)
            }
        }
    }

    private var start: CGFloat { under == .notes && leafing.choosable ? PolkaPieceLeafToggle.room : PolkaSpace.md }

    private var states: States {
        States(moving: signs.moving != nil, zoomed: zoom.shown, loading: !session.ready && !session.soundFailed, trace: trace.shown,
               walk: links != nil && labels.heldWalk != nil)
    }

    @ViewBuilder private func notice(_ lasting: Lasting) -> some View {
        switch lasting {
        case .moving:
            PolkaNotice(text: text["polkaPiece.label.move.ask"], dismiss: PolkaAction(title: text["polkaPiece.label.move.stop"]) { signs.ask(nil) })
        case .zoomed(let zoomed):
            PolkaNotice(text: text.format("polkaPiece.zoomed", zoomed), spoken: spoken(text.format("polkaPiece.zoomed", zoomed), "polkaPiece.zoomed.more"),
                        action: PolkaAction(title: text["polkaPiece.normalSize"], perform: session.normalSize))
        case .soundLoading:
            PolkaNotice(text: text["polkaPiece.soundLoading"], spoken: spoken(text["polkaPiece.soundLoading"], "polkaPiece.soundLoading.more"))
        case .trace:
            PolkaNotice(text: text["polkaPiece.trace"], spoken: spoken(text["polkaPiece.trace"], "polkaPiece.trace.more"),
                        action: PolkaAction(title: text["polkaPiece.trace.hide"]) { trace.show(false) })
                .accessibilityIdentifier("ml-trace-notice")
        case .walk:
            if let links, let walk = labels.heldWalk { PolkaLabelWalkLine(session: session, labels: labels, walk: walk, links: links) }
        }
    }

    /// What VoiceOver hears of what lasts: the words and what explains them.
    private func spoken(_ words: String, _ more: String) -> String { PolkaSessionNotice.sentences(words, text[more]) }
}

/// The notice of the notes' session with its button.
struct PolkaPieceTells: View {
    let session: PolkaPieceSession
    @ObservedObject private var told: PolkaTold
    /// Over the piece's PDF, the way to the notes; over them nothing, as they are there (`PolkaPdfBeside`).
    private let openNotes: () -> Void
    /// The stylus of the PDF the notice is told over; nil over the notes, whose own it then is.
    private let pdfSteps: (any StepsKeeper)?
    @Environment(\.polkaMainNotes) private var mainNotes

    init(session: PolkaPieceSession, openNotes: @escaping () -> Void, pdfSteps: (any StepsKeeper)? = nil) {
        self.session = session
        told = session.told
        self.openNotes = openNotes
        self.pdfSteps = pdfSteps
    }

    private var text: UIText { session.text }

    var body: some View {
        if let shown = told.notice {
            PolkaPieceTold(notice: shown, text: text, bringBack: { session.bringPlaceBack() }, offer: shown.offer.flatMap(action))
        }
    }

    /// What a notice's own button does (`PolkaSessionNotice.Offer`): each the step of the part that owns it; nil for what every screen
    /// of the piece does alike (PolkaPieceTold).
    private func action(_ offer: PolkaSessionNotice.Offer) -> PolkaAction? {
        let title = offer.title(text)
        switch offer {
        case .undoPhrases: return PolkaAction(title: title, perform: session.phrases.undoEdit)
        case .undoSections:
            return PolkaAction(title: title) {
                told.close()
                session.offers.structure.undo()
            }
        case .putPhraseBack: return PolkaAction(title: title, perform: session.phrases.putPhraseBack)
        case .putLabelBack: return PolkaAction(title: title, perform: session.labels.putBack)
        case .putBookmarkBack: return PolkaAction(title: title, perform: session.phrases.bookmarks.putBack)
        case .putConversationBack: return PolkaAction(title: title, perform: PolkaPieceAssistant(session).putConversationBack)
        case .putDrawingsBack: return PolkaAction(title: title) { (pdfSteps ?? session.score.stylus).back() }
        case .putDraftBack: return PolkaAction(title: title, perform: session.tools.drafts.putBack)
        case .putTakeBack:
            return PolkaAction(title: title) {
                told.close()
                session.tools.takes.putBack()
            }
        case .putNoteBack:
            return PolkaAction(title: title) {
                told.close()
                session.score.marksModel.desk.putBack()
            }
        case .bringMainBack:
            return PolkaAction(title: title) {
                told.close()
                mainNotes?.bringBack(from: session)
            }
        // A draft's try is put back or taken out on its own sheet (PolkaDraftTells).
        case .bringMaterialBack, .putTryBack, .undoTry, .openInNotes, .takeOfferOut: return nil
        case .openNotes:
            return PolkaAction(title: title) {
                told.close()
                openNotes()
            }
        }
    }
}

/// What stands over the notes' edges (canvas B-103, NT-09): while half of the next page shows over this one, the names of the
/// two halves, and while the cursor is out of sight the way back to it (PolkaCursorSign). The
/// messages stand on the piece's line (PolkaPieceLine). The page draws none of these, so none engraves
/// the notes again.
struct PolkaPieceOverNotes: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var score: ScoreController
    /// Not with the panels away, the sheet being for reading alone, nor over the falling notes, which show the cursor's moment themselves (E-large-25).
    let cursorSign: Bool

    init(session: PolkaPieceSession, cursorSign: Bool) {
        self.session = session
        self.cursorSign = cursorSign
        score = session.score
    }

    private var text: UIText { session.text }

    var body: some View {
        if let area = score.aheadArea.map { score.inView($0) } { halves(area) }
        if cursorSign { PolkaEyeOpen(eye: session.sheet.eye) { PolkaCursorSign(session: session) } }
    }

    /// The names of the two halves while half of the next page shows over this one (B-103): at the seam's end, the next
    /// page's start over the seam and this page's end under it, each a plate with its arrow.
    private func halves(_ area: CGRect) -> some View {
        let page = score.pages.first
        // Two plates of one height, the seam between them: a frame twice as high as the seam is deep has it in its middle.
        return VStack(alignment: .trailing, spacing: PolkaSpace.sm + PolkaSpace.sm) {
            label(text.format("polkaPiece.half.next", String(page + 1)), icon: .up)
            label(text.format("polkaPiece.half.this", String(page)), icon: .down)
        }
        .frame(width: max(area.maxX - PolkaSpace.sm, 0), height: max(area.maxY + area.maxY, 0), alignment: .trailing)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func label(_ words: String, icon: PolkaIconName) -> some View {
        HStack(spacing: PolkaSpace.xs) {
            PolkaIcon(icon, size: PolkaMeasure.iconSmall)
            Text(words).polkaText(PolkaType.labelSm)
        }
        .foregroundStyle(PolkaColor.text2)
        .padding(.horizontal, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
        .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
    }
}
