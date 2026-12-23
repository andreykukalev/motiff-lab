import SwiftUI

/// The notes' notices (kit rules, «Весь холст в виде «Лист на пюпитре»»: light strips of paper, two to four words, what
/// explains them in an (i); canvas B-64, B-104, B-105), laid by the screen over the notes' foot, above the strip (the
/// open one too, `lift`), so the shelf's controls stay in reach: the notes zoomed by a pinch with the way back to
/// their size (kit rules, «У каждого жеста есть видимая альтернатива кнопкой»), what the session tells (the digits
/// just kept as the musician's among it, with the way back, and «Место не выбрано» with «Выбрать фразу N»), else
/// that the sound is still loading (B-14), and, while the trace of the work shows, its strip (PolkaWorkTraceNotice).
/// The page draws none of these, so none engraves the notes again.
struct PolkaPieceNotices: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var strip: PolkaStripModel
    /// Observed for the notice the session tells (PolkaTold).
    @ObservedObject var told: PolkaTold
    /// How far from the left they start: past the place's popover while it is open, which would lie over them.
    let inset: CGFloat
    @StateObject private var zoom: PolkaZoomWatch

    init(session: PolkaPieceSession, inset: CGFloat) {
        self.session = session
        strip = session.strip
        told = session.told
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
            if let shown = told.notice {
                PolkaPieceTold(notice: shown, text: text, bringBack: session.bringBack, offer: shown.offer.map(action),
                               read: told.setRead)
            } else if !session.ready, !session.soundFailed {
                PolkaNotice(text: text["polkaPiece.soundLoading"], detail: text["polkaPiece.soundLoading.more"])
            }
            PolkaWorkTraceNotice(trace: session.tools.trace, text: text)
        }
    }

    /// What a notice's own button does (`PolkaSessionNotice.Offer`): each the step of the part that owns it. The
    /// phrase chosen, its notice goes: the notice of the new place stands in its place (E-rule19-3).
    private func action(_ offer: PolkaSessionNotice.Offer) -> PolkaAction {
        let title = offer.title(text)
        switch offer {
        case .undoPhrases: return PolkaAction(title: title, perform: session.phrases.undoEdit)
        case .putLabelBack: return PolkaAction(title: title, perform: session.labels.putBack)
        case .putConversationBack: return PolkaAction(title: title, perform: PolkaPieceAssistant(session).putConversationBack)
        case .undoKeptFingers: return PolkaAction(title: title, perform: session.score.fingering.undoKept)
        case .choosePhrase(let number, _):
            return PolkaAction(title: title) {
                told.close()
                if let own = session.score.selectionModel.phrases?.place(phrase: number, part: nil) { session.phrases.choose(own) }
            }
        }
    }
}

/// What stands over the notes' edges (canvas B-103): while half of the next page shows over this one, the names of the
/// two halves. The way back to the sound's cursor and the pages in view are the open strip's (PolkaPieceStrip), the
/// notices stand over the notes' foot (PolkaPieceNotices). The page draws none of these, so none engraves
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
