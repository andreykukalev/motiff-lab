import SwiftUI

/// «Игра с листа» (canvas B-27; ADR 0036's concert mode, page-concert.ts): only the pages and the musician's own marks over
/// the whole screen. A cover over the notes takes every touch, so nothing is chosen, marked or zoomed: a tap on the left
/// half turns back and on the right half forward, a swipe across the same, the keys and pedals as ever (the web view keeps
/// the keyboard, and Esc or Cmd+. leaves: `TurningWebView`). The exit slider at the top's middle (kit «Игра с листа:
/// выход сдвигом», D-01…D-03), slid to its end, leaves; the page in view is at the bottom. VoiceOver has the cover as one
/// element whose actions turn the pages and leave, the escape leaving too, and the slider as a button that leaves.
struct PolkaSightReading: View {
    let session: PolkaPieceSession
    @ObservedObject var score: ScoreController

    init(session: PolkaPieceSession) {
        self.session = session
        score = session.score
    }

    private var text: UIText { session.text }

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in session.turn(tap.location.x < proxy.size.width / 2 ? -1 : 1) })
                .simultaneousGesture(DragGesture().onEnded { drag in swiped(drag.translation) })
        }
        .overlay(alignment: .bottom) {
            Text(session.sightReadingPages)
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .padding(PolkaSpace.md)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["polkaPiece.sightReading"])
        .accessibilityValue(session.sightReadingPages)
        .accessibilityActions {
            Button(text["pageView.next"]) { session.turn(1) }
            Button(text["pageView.previous"]) { session.turn(-1) }
            Button(text["polkaPiece.sightReading.leave"], action: session.endSightReading)
        }
        .accessibilityAction(.escape, session.endSightReading)
        // After the cover's element, so the slider is an element of its own (Switch Control reaches it).
        .overlay(alignment: .top) {
            PolkaExitSlider(name: text["polkaPiece.sightReading.leave"], slide: text["polkaPiece.sightReading.slide"],
                            release: text["polkaPiece.sightReading.release"], leave: session.endSightReading)
                .padding(.top, PolkaSize.exitSliderTop)
        }
    }

    /// A swipe across turns: to the left forward, to the right back; one mostly up or down does nothing.
    private func swiped(_ move: CGSize) {
        guard abs(move.width) > abs(move.height), abs(move.width) >= PolkaSize.touchMin else { return }
        session.turn(move.width < 0 ? 1 : -1)
    }
}
