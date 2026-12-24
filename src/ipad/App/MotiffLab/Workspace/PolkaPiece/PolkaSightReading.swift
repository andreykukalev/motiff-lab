import SwiftUI

/// «Игра с листа» (canvas B-27; ADR 0036's concert mode, page-concert.ts), over the notes and over a PDF: only the pages and
/// the musician's own marks on the whole screen. A cover over them takes every touch, so nothing is chosen, marked or zoomed: a tap on the left
/// half turns back and on the right half forward, a swipe across the same, the keys and pedals as ever (the pages' view keeps
/// the keyboard, and Esc or Cmd+. leaves: `TurningWebView`, `BarPdfView`). The exit slider at the top's middle (kit «Игра с листа:
/// выход сдвигом», D-01…D-03), slid to its end, leaves; the page in view is at the bottom. VoiceOver has the cover as one
/// element whose actions turn the pages and leave, the escape leaving too, and the slider as a button that leaves.
struct PolkaSightReading: View {
    let text: UIText
    /// The pages in view: for VoiceOver, and as they are shown.
    let spoken: String
    let shown: String
    /// The slider and the pages in view stand in a band of `sight-band` over a PDF's pages, whose print begins at the
    /// sheet's edge; else over the notes' margin, the pages in view at the foot.
    var banded = false
    let turn: (_ by: Int) -> Void
    let leave: () -> Void

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in turn(tap.location.x < proxy.size.width / 2 ? -1 : 1) })
                .simultaneousGesture(DragGesture().onEnded { drag in swiped(drag.translation) })
        }
        .overlay(alignment: banded ? .topTrailing : .bottom) {
            Text(shown)
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .padding(banded ? 0 : PolkaSpace.md)
                .padding(.trailing, banded ? PolkaSpace.xxl : 0)
                .frame(height: banded ? PolkaMeasure.sightBand : nil)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["polkaPiece.sightReading"])
        .accessibilityValue(spoken)
        .accessibilityActions {
            Button(text["pageView.next"]) { turn(1) }
            Button(text["pageView.previous"]) { turn(-1) }
            Button(text["polkaPiece.sightReading.leave"], action: leave)
        }
        .accessibilityAction(.escape, leave)
        // After the cover's element, so the slider is an element of its own (Switch Control reaches it).
        .overlay(alignment: .top) {
            PolkaExitSlider(name: text["polkaPiece.sightReading.leave"], slide: text["polkaPiece.sightReading.slide"],
                            release: text["polkaPiece.sightReading.release"], leave: leave)
                .padding(.top, banded ? (PolkaMeasure.sightBand - PolkaSize.exitSlider.height) / 2 : PolkaSize.exitSliderTop)
        }
    }

    /// A swipe across turns: to the left forward, to the right back; one mostly up or down does nothing.
    private func swiped(_ move: CGSize) {
        guard abs(move.width) > abs(move.height), abs(move.width) >= PolkaSize.touchMin else { return }
        turn(move.width < 0 ? 1 : -1)
    }
}

/// Sight-reading over the notes, which say themselves which pages are in view.
struct PolkaNotesSightReading: View {
    let session: PolkaPieceSession
    @ObservedObject var score: ScoreController

    init(session: PolkaPieceSession) {
        self.session = session
        score = session.score
    }

    var body: some View {
        PolkaSightReading(text: session.text, spoken: session.sightReadingPages, shown: session.sightReadingPages,
                          turn: { session.turn($0) }, leave: session.endSightReading)
    }
}
