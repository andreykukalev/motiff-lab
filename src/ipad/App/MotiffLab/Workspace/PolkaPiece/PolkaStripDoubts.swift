import SwiftUI

/// What the reading of a PDF left in doubt, on the piece's map (canvas PD-18): a ring over each bar that may be wrong, and
/// at the place of pages not read a short dashed mark on the line, as they have no length in the piece's time. Laid over the map's picture
/// (PolkaPieceMapPicture).
struct PolkaStripDoubts: View {
    let track: PolkaMapTrack
    let grown: Bool
    let bars: [CheckShelf.DoubtfulBar]
    let unread: [ScoreDoubts.Unread]

    var body: some View {
        Canvas { context, _ in draw(in: &context) }
    }

    private func draw(in context: inout GraphicsContext) {
        let y = grown ? PolkaMapMeasure.lineY : PolkaMapMeasure.restLineY, width = track.end
        let (dash, gap) = (PolkaPdfMeasure.unreadStripDash, PolkaPdfMeasure.unreadStripGap)
        let half = dash + gap + dash / 2
        for place in unread {
            let middle = Self.within(place.after ? width : track.x(place.tick), half: half, width)
            var mark = Path()
            mark.move(to: CGPoint(x: middle - half, y: y))
            mark.addLine(to: CGPoint(x: middle + half, y: y))
            context.stroke(mark, with: .color(PolkaColor.paper), lineWidth: PolkaPdfMeasure.unreadStripHalo)
            context.stroke(mark, with: .color(PolkaColor.warn), style: StrokeStyle(lineWidth: PolkaPdfMeasure.unreadStrip, dash: [dash, gap]))
        }
        let side = PolkaPdfMeasure.doubtStrip
        for bar in bars {
            let middle = Self.within(track.x((bar.span.lowerBound + bar.span.upperBound) / 2), half: side, width)
            let ring = CGRect(x: middle - side / 2, y: y - PolkaPdfMeasure.doubtStripAbove - side / 2, width: side, height: side)
            context.stroke(Path(ellipseIn: ring), with: .color(PolkaColor.warn), lineWidth: PolkaPdfMeasure.doubtLine)
        }
    }

    /// A mark's middle, the mark whole on the track.
    nonisolated static func within(_ middle: CGFloat, half: CGFloat, _ width: CGFloat) -> CGFloat {
        max(half, min(middle, width - half))
    }
}
