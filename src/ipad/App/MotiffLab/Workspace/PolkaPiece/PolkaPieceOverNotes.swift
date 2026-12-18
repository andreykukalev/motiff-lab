import SwiftUI

/// What stands over the notes' edges (canvas B-103, B-104; kit rules, «У каждого жеста есть видимая альтернатива
/// кнопкой»): the notes zoomed by a pinch with the way back to their size, the session's notice, and, while half of the
/// next page shows over this one, the names of the two halves. The way back to the sound's cursor and the page in view
/// stand in the page's margin under the notes instead (PolkaPieceMargin). The page draws none of these, so none engraves
/// the notes again.
struct PolkaPieceOverNotes: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var score: ScoreController
    @StateObject private var zoom: PolkaZoomWatch

    init(session: PolkaPieceSession) {
        self.session = session
        score = session.score
        _zoom = StateObject(wrappedValue: PolkaZoomWatch(score: session.score))
    }

    private var text: UIText { session.text }

    var body: some View {
        ZStack {
            if let area = score.aheadArea.map { score.inView($0) } { halves(area) }
            PolkaPieceOverFoot {
                if let zoomed = zoom.shown {
                    PolkaNotice(text: text.format("polkaPiece.zoomed", zoomed),
                                action: PolkaAction(title: text["polkaPiece.normalSize"], perform: session.normalSize))
                }
                told
            }
        }
    }

    /// The notice above the shelf (kit rules, «Компоненты и состояния»; B-103, B-105, where it stands over the foot of the
    /// notes): what the session tells, else that the sound is still loading (B-14). It never
    /// lies on the shelf, whose controls stay in reach while it shows.
    @ViewBuilder private var told: some View {
        if let shown = session.notice {
            PolkaPieceTold(notice: shown, text: text, bringBack: session.bringBack)
        } else if !session.ready, !session.soundFailed {
            PolkaNotice(text: text["polkaPiece.soundLoading"])
        }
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
