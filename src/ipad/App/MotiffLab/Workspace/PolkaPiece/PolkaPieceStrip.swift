import SwiftUI

/// The whole piece in one line (kit rules, «Области»: 28 high and a touch zone of 44 reaching over the notes, always over
/// the shelf; canvas B-01, B-62): the piece's time across the screen's width on `ledge-2`, the stretch in view framed in
/// `control-border`, the chosen place framed in `edge` (kit rules, «Итоги проверки 15 декабря»: the place by a frame, not
/// by colour alone) and the sound's position a `brass` line. A touch or a drag goes to that place in the piece; VoiceOver
/// turns the pages with a swipe up or down.
struct PolkaPieceStrip: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var player: Player
    @ObservedObject var selection: SelectionModel
    @ObservedObject var score: ScoreController

    init(session: PolkaPieceSession) {
        self.session = session
        player = session.player
        selection = session.score.selectionModel
        score = session.score
    }

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in draw(in: &context, size: size) }
                .frame(height: PolkaSize.strip)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in go(to: drag.location.x, width: proxy.size.width) })
        }
        .frame(height: PolkaSize.touchMin)
        .padding(.top, PolkaSize.strip - PolkaSize.touchMin)
        .accessibilityElement()
        .accessibilityLabel(session.text["polkaPiece.strip"])
        .accessibilityIdentifier("ml-strip")
        .accessibilityValue(session.text.format("polkaPiece.strip.value", String(score.pages.first), String(score.pages.count)))
        .accessibilityAdjustableAction { direction in session.turn(direction == .increment ? 1 : -1) }
    }

    private var end: Double { max(session.pieceEnd, 1) }

    private func x(_ tick: Double, _ width: CGFloat) -> CGFloat {
        CGFloat(min(max(tick / end, 0), 1)) * width
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let whole = CGRect(origin: .zero, size: size)
        context.fill(Path(whole), with: .color(PolkaColor.ledge2))
        context.fill(Path(CGRect(x: 0, y: size.height / 2, width: size.width, height: PolkaSize.lineWidth)), with: .color(PolkaColor.onLedgeMuted))
        if let place = selection.selection {
            let frame = CGRect(x: x(place.onset, size.width), y: 0, width: max(x(place.end, size.width) - x(place.onset, size.width), PolkaMeasure.placeEdge), height: size.height)
            context.stroke(Path(frame.insetBy(dx: PolkaMeasure.placeEdge / 2, dy: PolkaMeasure.placeEdge / 2)), with: .color(PolkaColor.edge), lineWidth: PolkaMeasure.placeEdge)
        }
        if let view = session.inView {
            let frame = CGRect(x: x(view.lowerBound, size.width), y: 0, width: x(view.upperBound, size.width) - x(view.lowerBound, size.width), height: size.height)
            context.stroke(Path(frame.insetBy(dx: PolkaMeasure.controlBorderWidth / 2, dy: PolkaMeasure.controlBorderWidth / 2)), with: .color(PolkaColor.controlBorder), lineWidth: PolkaMeasure.controlBorderWidth)
        }
        // The line whole at the piece's ends too, where half of it would fall off the strip.
        let sound = min(max(x(player.tick, size.width) - PolkaMeasure.soundLine / 2, 0), size.width - PolkaMeasure.soundLine)
        context.fill(Path(CGRect(x: sound, y: 0, width: PolkaMeasure.soundLine, height: size.height)), with: .color(PolkaColor.brass))
    }

    /// A touch on the strip: the notes go to that place in the piece.
    private func go(to location: CGFloat, width: CGFloat) {
        guard width > 0 else { return }
        session.show(tick: Double(min(max(location / width, 0), 1)) * end)
    }
}
