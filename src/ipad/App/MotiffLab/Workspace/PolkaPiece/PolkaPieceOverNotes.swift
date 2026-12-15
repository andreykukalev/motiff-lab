import SwiftUI

/// What stands over the notes' edges (canvas B-66, B-103, B-104; kit rules, «У каждого жеста есть видимая альтернатива
/// кнопкой»): the way back to the playing when the musician has moved the notes away from it, the notes zoomed by a pinch
/// with the way back to their size, the page in view with the buttons that turn it, and, while half of the next page
/// shows over this one, the names of the two halves. The page draws none of these, so none engraves the notes again.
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
            VStack(spacing: PolkaSpace.sm) {
                Spacer(minLength: 0)
                if let zoomed = zoom.shown {
                    PolkaNotice(text: text.format("polkaPiece.zoomed", zoomed),
                                action: PolkaAction(title: text["polkaPiece.normalSize"], perform: session.normalSize))
                } else if session.playing, let away = score.playheadAway {
                    backToPlay(bar: session.player.barNumber(at: away))
                }
                HStack {
                    Spacer(minLength: 0)
                    pageCounter
                }
            }
            .padding(PolkaSpace.md)
        }
    }

    /// «Вернуться к игре · такт 5» and why the page does not follow (B-66).
    private func backToPlay(bar: Int?) -> some View {
        VStack(spacing: PolkaSpace.xs) {
            Button(action: session.returnToPlay) {
                HStack(spacing: PolkaSpace.sm) {
                    PolkaIcon(.down)
                    Text(bar.map { text.format("polkaPiece.backToPlay.bar", String($0)) } ?? text["polkaPiece.backToPlay"])
                }
            }
            .buttonStyle(.polka(.main))
            .accessibilityLabel(bar.map { text.format("polkaPiece.backToPlay.spoken", String($0)) } ?? text["polkaPiece.backToPlay"])
            Text(text[pageViews.settings.turning == .scroll ? "polkaPiece.scrolledAway" : "polkaPiece.turnedAway"])
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .padding(.horizontal, PolkaSpace.sm)
                .background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
        }
    }

    /// The page in view (brief 4.2.6), «стр. 1 → 2 из 4» while half of the next shows (B-103); in «По страницам» with the
    /// buttons that turn it, which are what a swipe or a tap at the edge does.
    private var pageCounter: some View {
        let pages = score.pages
        let words: String
        if score.aheadArea != nil, pages.first < pages.count {
            words = text.format("polkaPiece.page.ahead", String(pages.first), String(pages.first + 1), String(pages.count))
        } else if pages.last > pages.first {
            words = text.format("polkaPiece.pages", String(pages.first), String(pages.last), String(pages.count))
        } else {
            words = text.format("polkaPiece.page", String(pages.first), String(pages.count))
        }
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

    /// The names of the two halves while half of the next page shows over this one (B-103): the next page's start over its
    /// half, this page's end under it.
    private func halves(_ area: CGRect) -> some View {
        let page = score.pages.first
        return ZStack(alignment: .topLeading) {
            label(text.format("polkaPiece.half.next", String(page + 1)))
                .offset(x: area.minX + PolkaSpace.sm, y: area.minY + PolkaSpace.sm)
            label(text.format("polkaPiece.half.this", String(page)))
                .offset(x: area.minX + PolkaSpace.sm, y: area.maxY + PolkaSpace.sm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func label(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaSpace.xs)
            .background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.xs))
    }
}
