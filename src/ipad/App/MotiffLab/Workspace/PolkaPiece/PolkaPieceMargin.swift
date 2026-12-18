import SwiftUI

/// The notes' page margin under their last system (Andrei's answer 2 of 18.12, «капсула и плашка в поле страницы»): a strip
/// of paper under the notes' view, where «Вернуться к курсору · такт N» (C-07) and the page in view with its turn buttons
/// stand, so they never cover a note, in either orientation and in every view of the pages. It is always laid out (under a
/// recording too, drawn empty), so the notes' view never changes its size as the capsule comes and goes. It lies in the
/// screen under the dialogs and popovers (`PolkaPieceFrame`'s `over`), which cover it as they cover the notes. What
/// stands over the notes themselves (the notices, the two halves' plates) is PolkaPieceOverNotes.
struct PolkaPieceMargin: View {
    /// The margin's height: a touch target with the kit's `sm` above and below it.
    static let height = PolkaSize.touchMin + PolkaSpace.sm + PolkaSpace.sm

    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var score: ScoreController
    @ObservedObject private var pageViews = PageViewModel.shared
    /// Whether its controls show: not while a recording's screen covers the notes.
    let shown: Bool

    init(session: PolkaPieceSession, shown: Bool) {
        self.session = session
        score = session.score
        self.shown = shown
    }

    private var text: UIText { session.text }

    var body: some View {
        // Three columns, the capsule in the middle one, so it stands at the notes' centre whatever the sides hold.
        HStack(spacing: PolkaSpace.md) {
            Group {
                if shown, score.playheadAway != nil, session.playing { notFollowing }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            if shown, let away = score.playheadAway { backToCursor(bar: session.player.barNumber(at: away)) }
            Group {
                if shown { pageCounter }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, PolkaSpace.md)
        .frame(height: Self.height)
        .background(PolkaColor.paper)
    }

    /// «Вернуться к курсору · такт 5» whenever the cursor is out of sight (kit rules, «Курсор звука, место и что звучит»;
    /// C-07; brief 6.8.4 item 9). C-07's look: a capsule 44 high on `paper` in a 2 pt `playhead` frame, the words in the
    /// `preset` style after a red mark 3×16. Its shadow and the mark's own measures come with the design branch's tokens;
    /// until then no shadow and the nearest measures (Andrei, 18.12, item 1).
    private func backToCursor(bar: Int?) -> some View {
        Button(action: session.returnToPlay) {
            HStack(spacing: PolkaSpace.sm) {
                Capsule().fill(PolkaColor.playhead)
                    .frame(width: PolkaMeasure.selectedBarHeight, height: PolkaSpace.lg)
                Text(bar.map { text.format("polkaPiece.backToCursor.bar", barsText($0, $0, text)) } ?? text["polkaPiece.backToCursor"])
                    .polkaText(PolkaType.preset)
                    .lineLimit(1)
            }
            .padding(.horizontal, PolkaSpace.xxl)
            .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaSize.touchMin / 2))
        .background(PolkaColor.paper, in: Capsule())
        .overlay { Capsule().strokeBorder(PolkaColor.playhead, lineWidth: PolkaMeasure.selectedBorder) }
        .fixedSize()
        .accessibilityLabel(bar.map { text.format("polkaPiece.backToCursor.spoken", barsText($0, $0, text)) } ?? text["polkaPiece.backToCursor"])
    }

    /// While it plays, why the page does not follow the cursor (B-66), beside the capsule in the margin, so it covers no
    /// note either. Standing, no line: nothing follows then (E-pagecursor-2).
    private var notFollowing: some View {
        Text(text[pageViews.settings.turning == .scroll ? "polkaPiece.scrolledAway" : "polkaPiece.turnedAway"])
            .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .multilineTextAlignment(.trailing)
            .lineLimit(2)
    }

    /// The page in view (brief 4.2.6), «стр. 1 → 2 из 4» while half of the next shows (B-103); in «По страницам» with the
    /// buttons that turn it, which are what a swipe or a tap at the edge does.
    private var pageCounter: some View {
        let pages = score.pages
        let turns = pageViews.settings.turning == .pages
        return HStack(spacing: 0) {
            if turns { turnButton(.left, by: -1, title: text["pageView.previous"], enabled: pages.first > 1) }
            Text(session.pagesInView).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
                .padding(.horizontal, turns ? 0 : PolkaSpace.sm)
                .accessibilityIdentifier("ml-page")
            if turns { turnButton(.right, by: 1, title: text["pageView.next"], enabled: pages.last < pages.count) }
        }
        .background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .overlay { RoundedRectangle(cornerRadius: PolkaRadius.md).strokeBorder(PolkaColor.hair, lineWidth: PolkaSize.lineWidth) }
        .fixedSize()
        .opacity(pages.count > 0 ? 1 : 0)
    }

    private func turnButton(_ icon: PolkaIconName, by: Int, title: String, enabled: Bool) -> some View {
        Button { session.turn(by) } label: {
            PolkaIcon(icon, size: PolkaMeasure.iconSmall).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.md))
        .disabled(!enabled)
        .accessibilityLabel(title)
    }
}
