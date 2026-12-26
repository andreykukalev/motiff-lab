import SwiftUI

/// The piece's line in its strip (PolkaPieceStrip), thin or open, by what «Стр. | Фразы» has chosen: the pages (canvas IN-20, IN-20b) or the
/// phrases (canvas IN-19, PS-03). Led along by a finger it turns the pages whichever it shows (PolkaLeafedLine). A touch of the open one
/// opens the page or the phrase under it; of the thin one it is the strip's, which opens. Neither moves the cursor or the place.
struct PolkaPieceStripLine: View {
    let track: PolkaPieceTrack
    let open: Bool
    /// The pages, not the phrases.
    let byPages: Bool
    /// Where each page starts, in ticks; empty until the pages have told.
    let starts: [Double]
    let shown: ClosedRange<Int>
    let phrases: PiecePhrases?
    let landing: (Int) -> ClosedRange<Int>
    let go: (Int) -> Void
    /// The notes go to a place in the piece, touched on the open phrases: to the start of the own phrase it is in.
    let jump: (Double) -> Void

    var body: some View {
        PolkaLeafedLine(map: map, least: open ? 0 : PolkaBehavior.touchSlop, touch: open && !byPages ? touch : nil, landing: landing, go: go) { map, touched in
            Canvas { context, size in
                guard byPages, let map else {
                    var track = self.track
                    track.touched = touched.flatMap { phrases?.unit(at: tick($0, size.width)) }?.number
                    return track.draw(in: &context, size: size, open: open)
                }
                let y = PolkaPieceTrack.line(size, open: open)
                if open { PolkaPagesLine.cells(map, y: y, in: &context) } else { PolkaPagesLine.draw(map, y: y, in: &context) }
                track.marks(in: &context, size: size, open: open)
            }
        }
    }

    private func map(_ width: CGFloat) -> PolkaPagesLineMap? {
        guard !starts.isEmpty else { return nil }
        return PolkaPagesLineMap(starts: (starts + [track.end]).map { track.x($0, width) }, shown: shown, open: open)
    }

    private func touch(_ x: CGFloat, _ width: CGFloat) {
        let tick = tick(x, width)
        jump(phrases?.unit(at: tick)?.selectableOnset ?? tick)
    }

    /// The place in the piece under a finger `x` across, on it past an end.
    private func tick(_ x: CGFloat, _ width: CGFloat) -> Double {
        width > 0 ? Double(min(max(x / width, 0), 1)) * track.end : 0
    }
}
