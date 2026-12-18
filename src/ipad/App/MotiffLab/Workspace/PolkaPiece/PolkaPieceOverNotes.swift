import SwiftUI

/// What stands over the notes' edges (canvas B-66, B-103, B-104; kit rules, «У каждого жеста есть видимая альтернатива
/// кнопкой»): the way back to the sound's cursor when the notes have moved away from it, playing or not (17.12, C-07),
/// the notes zoomed by a pinch with the way back to their size, the session's notice, the page in view with the buttons
/// that turn it, and, while half of the next page shows over this one, the names of the two halves. The page draws none of these, so none engraves the notes again.
struct PolkaPieceOverNotes: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var score: ScoreController
    @ObservedObject private var pageViews = PageViewModel.shared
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
                } else if let away = score.playheadAway {
                    backToCursor(bar: session.player.barNumber(at: away))
                }
                told
                HStack {
                    Spacer(minLength: 0)
                    pageCounter
                }
            }
        }
    }

    /// The notice above the shelf (kit rules, «Компоненты и состояния»; B-103, B-105, where it stands over the foot of the
    /// notes, above the page in view): what the session tells, else that the sound is still loading (B-14). It never
    /// lies on the shelf, whose controls stay in reach while it shows.
    @ViewBuilder private var told: some View {
        if let shown = session.notice {
            PolkaPieceTold(notice: shown, text: text, bringBack: session.bringBack)
        } else if !session.ready, !session.soundFailed {
            PolkaNotice(text: text["polkaPiece.soundLoading"])
        }
    }

    /// «Вернуться к курсору · такт 5» whenever the cursor is out of sight (kit rules, «Курсор звука, место и что звучит»;
    /// C-07; brief 6.8.4 item 9), and while it plays why the page does not follow it (B-66). C-07's look: a capsule 44 high
    /// on `paper` in a 2 pt `playhead` frame, the words in the `preset` style after a red mark 3×16. Its shadow and the
    /// mark's own measures come with the design branch's tokens; until then no shadow and the nearest measures (Andrei,
    /// 18.12, item 1).
    private func backToCursor(bar: Int?) -> some View {
        VStack(spacing: PolkaSpace.xs) {
            Button(action: session.returnToPlay) {
                HStack(spacing: PolkaSpace.sm) {
                    Capsule().fill(PolkaColor.playhead)
                        .frame(width: PolkaMeasure.selectedBarHeight, height: PolkaSpace.lg)
                    Text(bar.map { text.format("polkaPiece.backToCursor.bar", barsText($0, $0, text)) } ?? text["polkaPiece.backToCursor"])
                        .polkaText(PolkaType.preset)
                }
                .padding(.horizontal, PolkaSpace.xxl)
                .frame(minHeight: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaSize.touchMin / 2))
            .background(PolkaColor.paper, in: Capsule())
            .overlay { Capsule().strokeBorder(PolkaColor.playhead, lineWidth: PolkaMeasure.selectedBorder) }
            .accessibilityLabel(bar.map { text.format("polkaPiece.backToCursor.spoken", barsText($0, $0, text)) } ?? text["polkaPiece.backToCursor"])
            if session.playing { // standing, no line: nothing follows then (E-pagecursor-2)
                Text(text[pageViews.settings.turning == .scroll ? "polkaPiece.scrolledAway" : "polkaPiece.turnedAway"])
                    .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .padding(.horizontal, PolkaSpace.sm)
                    .background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
            }
        }
    }

    /// The page in view (brief 4.2.6), «стр. 1 → 2 из 4» while half of the next shows (B-103); in «По страницам» with the
    /// buttons that turn it, which are what a swipe or a tap at the edge does.
    private var pageCounter: some View {
        let pages = score.pages
        let words = session.pagesInView
        let turns = pageViews.settings.turning == .pages
        return HStack(spacing: 0) {
            if turns { turnButton(.left, by: -1, title: text["pageView.previous"], enabled: pages.first > 1) }
            Text(words).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
                .padding(.horizontal, turns ? 0 : PolkaSpace.sm)
                .accessibilityIdentifier("ml-page")
            if turns { turnButton(.right, by: 1, title: text["pageView.next"], enabled: pages.last < pages.count) }
        }
        .background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .overlay { RoundedRectangle(cornerRadius: PolkaRadius.md).strokeBorder(PolkaColor.hair, lineWidth: PolkaSize.lineWidth) }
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
