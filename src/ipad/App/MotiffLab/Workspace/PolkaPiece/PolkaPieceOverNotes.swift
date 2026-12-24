import SwiftUI

/// The notes' notices that stay for as long as what they tell of (kit rules, «Весь холст в виде «Лист на пюпитре»»:
/// light strips of paper, two to four words, what explains them in an (i); canvas B-64, B-104, B-105), laid by the screen
/// over the notes' foot, above the strip (the open one too, `lift`): the notes zoomed by a pinch with the way back to
/// their size (kit rules, «У каждого жеста есть видимая альтернатива кнопкой»), that the sound is still loading (B-14),
/// and, while the trace of the work shows, its strip (PolkaWorkTraceNotice). What the session tells for the kit's 4 s
/// stands on the strip's line (PolkaPieceTellsOnLine). The page draws none of these, so none engraves the notes again.
struct PolkaPieceNotices: View {
    let session: PolkaPieceSession
    @ObservedObject var strip: PolkaStripModel
    /// How far from the right they end: before the place's popover while it is open, which would lie over them.
    let inset: CGFloat
    @StateObject private var zoom: PolkaZoomWatch

    init(session: PolkaPieceSession, inset: CGFloat) {
        self.session = session
        strip = session.strip
        self.inset = inset
        _zoom = StateObject(wrappedValue: PolkaZoomWatch(score: session.score))
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaPieceOverFoot(inset: inset, lift: strip.isOpen ? PolkaSize.strip - PolkaSize.stripRest : 0) {
            if let zoomed = zoom.shown {
                PolkaNotice(text: text.format("polkaPiece.zoomed", zoomed), detail: text["polkaPiece.zoomed.more"],
                            action: PolkaAction(title: text["polkaPiece.normalSize"], perform: session.normalSize))
            }
            PolkaSoundLoadingNotice(session: session)
            PolkaWorkTraceNotice(trace: session.tools.trace, text: text)
        }
    }
}

/// That the notes' sound is still loading (B-14): over their foot, and over that of their PDF, whose sound is theirs.
struct PolkaSoundLoadingNotice: View {
    @ObservedObject var session: PolkaPieceSession

    var body: some View {
        if !session.ready, !session.soundFailed {
            PolkaNotice(text: session.text["polkaPiece.soundLoading"], detail: session.text["polkaPiece.soundLoading.more"])
        }
    }
}

/// What the session tells, with the way back (kit rules, «Уведомление»: «над полкой», «Вернуть», 4 s): on the line of the
/// whole piece, close over the shelf, so no note is under it but what reaches the last few points over the line
/// (E-notice-2; decided without Andrei, 24.12). While the panels are away it stands in the middle of the clean paper's foot
/// instead (PolkaAwayFoot).
struct PolkaPieceTellsOnLine: View {
    let session: PolkaPieceSession
    @ObservedObject var told: PolkaTold
    /// The place's popover stands over the middle of the shelf: what is told ends before it.
    let besidePopover: Bool
    /// What «Открыть ноты» does (PolkaPieceTells).
    let openNotes: () -> Void
    @Environment(\.polkaPanelsAway) private var away

    init(session: PolkaPieceSession, besidePopover: Bool, openNotes: @escaping () -> Void) {
        self.session = session
        told = session.told
        self.besidePopover = besidePopover
        self.openNotes = openNotes
    }

    var body: some View {
        if told.notice != nil, !away {
            HStack(spacing: 0) {
                PolkaPieceTells(session: session, openNotes: openNotes)
                    .padding(.horizontal, PolkaSpace.md)
                    .padding(.trailing, besidePopover ? PolkaPlacePanel.popoverReach : 0)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if besidePopover { Color.clear.frame(maxWidth: .infinity, maxHeight: 0) }
            }
        }
    }
}

/// The notice of the notes' session with its button. The digits just kept as the musician's are told so, and «Место не
/// выбрано» while a panel is open.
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

/// What stands over the notes' edges (canvas B-103): while half of the next page shows over this one, the names of the
/// two halves. The way back to the sound's cursor and the pages in view are the open strip's (PolkaPieceStrip), the
/// notices stand over the notes' foot (PolkaPieceNotices) and on the strip's line (PolkaPieceTellsOnLine). The page draws none of these, so none engraves
/// the notes again.
struct PolkaPieceOverNotes: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var score: ScoreController

    init(session: PolkaPieceSession) {
        self.session = session
        score = session.score
    }

    private var text: UIText { session.text }

    var body: some View {
        if let area = score.aheadArea.map { score.inView($0) } { halves(area) }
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
