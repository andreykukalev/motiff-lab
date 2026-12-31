import SwiftUI

/// The strip at the sheet's right edge (kit rules, «Прокрутка»; canvas NT-08, ZV-01), of the notes, of a PDF and of a recording's wave: taken
/// and led it moves the sheet at once, by the map's rule (`PolkaGrip`). It is there while the sheet moves and a little after, a touch beside the
/// thumb is the sheet's, which is flicked on there too, and at rest there is none, so a hand on the edge of the sheet touches the sheet. One
/// that `stays` (`PolkaScrollWatch.stays`) has the sheet's edge to itself: its thumb is never shorter than `record-scroll-thumb`, and a touch
/// beside it brings the thumb there. VoiceOver scrolls by the map.
struct PolkaScrollStrip: View {
    @ObservedObject var watch: PolkaScrollWatch
    /// The finger on it, down it; nil without one.
    @GestureState private var finger: CGFloat?
    @State private var grip: PolkaGrip?

    var body: some View {
        if let place = watch.place {
            GeometryReader { proxy in
                let thumb = PolkaScrollThumb(place, down: proxy.size.height, least: watch.stays ? PolkaRecordMeasure.scrollThumb : PolkaMapMeasure.scrollTrack)
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: PolkaMapMeasure.scrollTrack / 2).fill(PolkaColor.surface3)
                    RoundedRectangle(cornerRadius: PolkaMapMeasure.scrollTrack / 2).fill(PolkaColor.controlBorder)
                        .frame(height: thumb.height)
                        .offset(y: thumb.top)
                }
                .frame(width: PolkaMapMeasure.scrollTrack)
                .frame(maxWidth: .infinity)
                .contentShape(PolkaScrollReach(thumb: watch.stays ? nil : thumb))
                .gesture(DragGesture(minimumDistance: 0).updating($finger) { drag, finger, _ in finger = drag.location.y })
                .onChange(of: finger) { was, now in led(thumb, from: was, to: now) }
            }
            .frame(width: PolkaSize.touchMin)
            .padding(.vertical, PolkaMapMeasure.scrollInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            .accessibilityHidden(true)
        }
    }

    /// The finger came down, moved or was lifted. Changes `grip` and scrolls the sheet.
    private func led(_ thumb: PolkaScrollThumb, from was: CGFloat?, to now: CGFloat?) {
        guard let now else {
            grip = nil
            watch.hold(false)
            return
        }
        // A grip kept from before is another touch's: the strip may have gone from under the finger.
        guard was != nil, let held = grip else {
            let taken = thumb.taken(at: now)
            grip = taken
            watch.hold(true)
            if !taken.inside { watch.go(to: thumb.sheet(at: now, taken)) }
            return
        }
        watch.go(to: thumb.sheet(at: now, held))
    }
}

/// The strip's thumb down its track, `down` points long: as much of it as shows of the sheet, never shorter than `least`, and from end to
/// end as the sheet scrolls from end to end.
struct PolkaScrollThumb: Equatable {
    let height: CGFloat
    let top: CGFloat
    private let down: CGFloat
    /// The farthest the sheet scrolls.
    private let end: Double

    init(_ place: PolkaScrollWatch.Place, down: CGFloat, least: CGFloat) {
        let view = place.view.upperBound - place.view.lowerBound
        self.down = max(down, 1)
        end = place.length - view
        height = min(max(self.down * CGFloat(view / place.length), least), self.down)
        top = (self.down - height) * CGFloat(place.view.lowerBound / max(end, .ulpOfOne))
    }

    /// The finger comes down on the strip.
    func taken(at finger: CGFloat) -> PolkaGrip {
        PolkaGrip(at: Double(finger), window: Double(top)..<Double(top + height), least: Double(PolkaSize.touchMin))
    }

    /// How far down the sheet is with the finger there.
    func sheet(at finger: CGFloat, _ grip: PolkaGrip) -> Double {
        grip.window(at: Double(finger), width: Double(height), length: Double(down)).lowerBound / max(Double(down - height), .ulpOfOne) * end
    }
}

/// Where the strip is touched: along its `thumb`'s height, at least a touch target's; the whole of it with none.
private struct PolkaScrollReach: Shape {
    let thumb: PolkaScrollThumb?

    func path(in rect: CGRect) -> Path {
        guard let thumb else { return Path(rect) }
        let more = max(PolkaSize.touchMin - thumb.height, 0) / 2
        return Path(CGRect(x: rect.minX, y: thumb.top - more, width: rect.width, height: thumb.height + 2 * more))
    }
}
