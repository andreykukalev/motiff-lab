import SwiftUI

/// What the reading of a PDF left in doubt, on the piece's strip (canvas PD-18): a ring over each bar that may be wrong, and
/// at the place of pages not read a short dashed mark on the line, as they have no length in the piece's time.
struct PolkaStripDoubts {
    let bars: [CheckShelf.DoubtfulBar]
    let unread: [ScoreDoubts.Unread]

    /// `y`, the piece's line; `ringsAt`, the rings' middle; `x`, where a tick lies in the track's `width`.
    func draw(in context: inout GraphicsContext, line y: CGFloat, ringsAt: CGFloat, width: CGFloat, x: (Double) -> CGFloat) {
        let (dash, gap) = (PolkaPdfMeasure.unreadStripDash, PolkaPdfMeasure.unreadStripGap)
        let half = dash + gap + dash / 2
        for place in unread {
            let middle = Self.within(place.after ? width : x(place.tick), half: half, width)
            var mark = Path()
            mark.move(to: CGPoint(x: middle - half, y: y))
            mark.addLine(to: CGPoint(x: middle + half, y: y))
            context.stroke(mark, with: .color(PolkaColor.paper), lineWidth: PolkaPdfMeasure.unreadStripHalo)
            context.stroke(mark, with: .color(PolkaColor.warn), style: StrokeStyle(lineWidth: PolkaPdfMeasure.unreadStrip, dash: [dash, gap]))
        }
        let side = PolkaPdfMeasure.doubtStrip
        for bar in bars {
            let middle = Self.within(x((bar.span.lowerBound + bar.span.upperBound) / 2), half: side, width)
            let ring = CGRect(x: middle - side / 2, y: ringsAt - side / 2, width: side, height: side)
            context.stroke(Path(ellipseIn: ring), with: .color(PolkaColor.warn), lineWidth: PolkaPdfMeasure.doubtLine)
        }
    }

    /// A mark's middle, the mark whole on the track.
    static func within(_ middle: CGFloat, half: CGFloat, _ width: CGFloat) -> CGFloat {
        max(half, min(middle, width - half))
    }
}
