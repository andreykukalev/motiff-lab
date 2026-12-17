import SwiftUI

/// «Игра с листа» (canvas B-27; ADR 0036's concert mode, page-concert.ts): only the pages and the musician's own marks over
/// the whole screen. A cover over the notes takes every touch, so nothing is chosen, marked or zoomed: a tap on the left
/// half turns back and on the right half forward, a swipe across the same, the keys and pedals as ever (the web view keeps
/// the keyboard). Its label at the top's end, held, leaves; the page in view is at the bottom. VoiceOver has it as one element
/// whose actions turn the pages and leave.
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
        .overlay(alignment: .topTrailing) { label }
        .overlay(alignment: .bottom) {
            Text(session.pagesInView)
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .padding(PolkaSpace.md)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["polkaPiece.sightReading"])
        .accessibilityValue(session.pagesInView)
        .accessibilityActions {
            Button(text["pageView.next"]) { session.turn(1) }
            Button(text["pageView.previous"]) { session.turn(-1) }
            Button(text["polkaPiece.sightReading.leave"], action: session.endSightReading)
        }
    }

    /// The label (B-27): what this is and how to leave it, held to leave; quiet at the top's end, on `paper` in a `line`
    /// frame, its words `text-muted`, so the page stays the page.
    private var label: some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.lock, size: PolkaMeasure.iconSmall)
            Text(text["polkaPiece.sightReading.hold"]).polkaText(PolkaType.labelSm)
        }
        .foregroundStyle(PolkaColor.textMuted)
        .padding(.horizontal, PolkaSpace.lg)
        .frame(minHeight: PolkaSize.touchMin)
        .background(PolkaColor.paper, in: Capsule())
        .overlay { Capsule().strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
        .contentShape(Capsule())
        .onLongPressGesture(perform: session.endSightReading)
        .padding(PolkaSpace.md)
    }

    /// A swipe across turns: to the left forward, to the right back; one mostly up or down does nothing.
    private func swiped(_ move: CGSize) {
        guard abs(move.width) > abs(move.height), abs(move.width) >= PolkaSize.touchMin else { return }
        session.turn(move.width < 0 ? 1 : -1)
    }
}
