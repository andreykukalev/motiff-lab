import SwiftUI

/// What stands on the line of the whole piece, close over the shelf, one strip of paper at a time (kit rules, «Уведомление»:
/// «над полкой»; «Весь холст в виде «Лист на пюпитре»»: two to four words, what explains them in an (i)), so no note is under
/// it but what reaches the last few points over the line (E-notice-2; Andrei, 25.12): what the session tells for the kit's
/// 4 s, with the way back; else what lasts (`Lasting`); else the app's observation at the
/// line's end (PolkaObservationOnLine). While the panels are away what is told stands in the middle of the clean paper's
/// foot instead (PolkaAwayFoot). The page draws none of these, so none engraves the notes again.
struct PolkaPieceLine: View {
    /// What tells of a state and stays as long as it.
    enum Lasting: Equatable {
        /// The notes zoomed by a pinch, how far, with the way back to their size (B-104; kit rules, «У каждого жеста есть
        /// видимая альтернатива кнопкой»).
        case zoomed(String)
        /// That the notes' sound is still loading (B-14).
        case soundLoading
        /// The trace of the work shows (brief 7.34): what it is and how it goes.
        case trace
        /// «С начала» in the shelf's middle put the place away: «Вернуть прежнее», until a place is chosen or the piece plays.
        case fromStart
        /// A label's walk holds the place: its ways on (PolkaLabelWalkLine).
        case walk
    }

    /// Which states there are to tell of.
    struct States {
        var zoomed: String?
        var loading = false
        var trace = false
        var fromStart = false
        var walk = false
    }

    /// What the line is of: the notes, the fingers' row in its place, or the notes' PDF.
    enum Under {
        case notes, fingers, pdf
    }

    /// The one that shows of what lasts. Over the fingers' row it would lie on the notes: only the zoom's, whose button has no
    /// other place; over a PDF none, all being the notes'.
    nonisolated static func lasting(_ under: Under, _ states: States) -> Lasting? {
        if under == .pdf { return nil }
        if let zoomed = states.zoomed { return .zoomed(zoomed) }
        if under == .fingers { return nil }
        if states.walk { return .walk }
        if states.fromStart { return .fromStart }
        return states.loading ? .soundLoading : states.trace ? .trace : nil
    }

    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var told: PolkaTold
    @ObservedObject var trace: PolkaWorkTrace
    @ObservedObject var asLeft: PolkaPieceAsLeft
    @ObservedObject var labels: PolkaPieceLabelsModel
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
    /// What «Открыть ноты» does (PolkaPieceTells).
    let openNotes: () -> Void
    @Environment(\.polkaPanelsAway) private var away

    init(session: PolkaPieceSession, under: Under, links: PolkaLabelLinks? = nil, besidePopover: Bool = false, labelling: Bool = false, openNotes: @escaping () -> Void = {}) {
        self.session = session
        told = session.told
        trace = session.tools.trace
        asLeft = session.offers.asLeft
        labels = session.labels
        selection = session.score.selectionModel
        _zoom = StateObject(wrappedValue: PolkaZoomWatch(score: session.score))
        self.under = under
        self.links = links
        self.besidePopover = besidePopover
        self.labelling = labelling
        self.openNotes = openNotes
    }

    private var text: UIText { session.text }

    var body: some View {
        let lasting = Self.lasting(under, states)
        if !away {
            // The walk's line has the new place's way back itself.
            if let notice = told.notice, !(lasting == .walk && notice.bringsBack) {
                if !(labelling && notice.ofLabels) {
                    PolkaOnLine(besidePopover: besidePopover) { PolkaPieceTells(session: session, openNotes: openNotes) }
                }
            } else if let lasting {
                PolkaOnLine(besidePopover: besidePopover) { notice(lasting) }
            } else if under == .notes, !besidePopover {
                PolkaObservationOnLine(session: session)
            }
        }
    }

    private var states: States {
        States(zoomed: zoom.shown, loading: !session.ready && !session.soundFailed, trace: trace.shown, fromStart: asLeft.before != nil,
               walk: links != nil && labels.heldWalk != nil)
    }

    @ViewBuilder private func notice(_ lasting: Lasting) -> some View {
        switch lasting {
        case .zoomed(let zoomed):
            PolkaNotice(text: text.format("polkaPiece.zoomed", zoomed), detail: text["polkaPiece.zoomed.more"],
                        action: PolkaAction(title: text["polkaPiece.normalSize"], perform: session.normalSize))
        case .soundLoading:
            PolkaNotice(text: text["polkaPiece.soundLoading"], detail: text["polkaPiece.soundLoading.more"])
        case .trace:
            PolkaNotice(text: text["polkaPiece.trace"], detail: text["polkaPiece.trace.more"],
                        action: PolkaAction(title: text["polkaPiece.trace.hide"]) { trace.show(false) })
                .accessibilityIdentifier("ml-trace-notice")
        case .fromStart:
            PolkaNotice(text: text["polkaPiece.fromStart"], action: PolkaAction(title: text["polkaPiece.label.bringBack"], perform: asLeft.bringBack))
        case .walk:
            if let links, let walk = labels.heldWalk { PolkaLabelWalkLine(session: session, labels: labels, walk: walk, links: links) }
        }
    }
}

/// A strip of paper at the start of the line over the shelf, the notes' or a PDF's, as high as its words; `besidePopover`, in
/// the half before the place's popover.
struct PolkaOnLine<Content: View>: View {
    var besidePopover = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 0) {
            content()
                .padding(.horizontal, PolkaSpace.md)
                .padding(.trailing, besidePopover ? PolkaPlacePanel.popoverReach : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
            if besidePopover { Color.clear.frame(maxWidth: .infinity, maxHeight: 0) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The notice of the notes' session with its button. The digits just kept as the musician's are told so, and «Место не
/// выбрано».
struct PolkaPieceTells: View {
    let session: PolkaPieceSession
    @ObservedObject private var told: PolkaTold
    /// Over the piece's PDF, the way to the notes; over them nothing, as they are there (`PolkaPdfBeside`).
    private let openNotes: () -> Void

    init(session: PolkaPieceSession, openNotes: @escaping () -> Void) {
        self.session = session
        told = session.told
        self.openNotes = openNotes
    }

    private var text: UIText { session.text }

    var body: some View {
        if let shown = told.notice {
            PolkaPieceTold(notice: shown, text: text, bringBack: session.bringBack, offer: shown.offer.map(action),
                           read: told.setRead)
        }
    }

    /// What a notice's own button does (`PolkaSessionNotice.Offer`): each the step of the part that owns it. The
    /// place chosen, its notice goes: the notice of the new place stands in its place (E-rule19-3).
    private func action(_ offer: PolkaSessionNotice.Offer) -> PolkaAction {
        let title = offer.title(text)
        switch offer {
        case .undoPhrases: return PolkaAction(title: title, perform: session.phrases.undoEdit)
        case .putLabelBack: return PolkaAction(title: title, perform: session.labels.putBack)
        case .putBookmarkBack: return PolkaAction(title: title, perform: session.phrases.bookmarks.putBack)
        case .putConversationBack: return PolkaAction(title: title, perform: PolkaPieceAssistant(session).putConversationBack)
        case .undoKeptFingers: return PolkaAction(title: title, perform: session.score.fingering.undoKept)
        case .openNotes:
            return PolkaAction(title: title) {
                told.close()
                openNotes()
            }
        case .choosePlace(let ticks, _):
            return PolkaAction(title: title) {
                told.close()
                session.offers.noPlace.choose(ticks)
            }
        }
    }
}

/// What stands over the notes' edges (canvas B-103, NT-09): while half of the next page shows over this one, the names of the
/// two halves, and while the cursor is out of sight the way back to it (PolkaCursorSign). The
/// notices stand on the piece's line (PolkaPieceLine). The page draws none of these, so none engraves
/// the notes again.
struct PolkaPieceOverNotes: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var score: ScoreController
    /// The panels are away: the sheet is for reading alone, with no sign on it.
    let away: Bool

    init(session: PolkaPieceSession, away: Bool) {
        self.session = session
        self.away = away
        score = session.score
    }

    private var text: UIText { session.text }

    var body: some View {
        if let area = score.aheadArea.map { score.inView($0) } { halves(area) }
        if !away { PolkaCursorSign(session: session) }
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
