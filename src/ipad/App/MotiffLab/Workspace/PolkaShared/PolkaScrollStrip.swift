import SwiftUI

/// The strip at the sheet's right edge (kit rules, «Прокрутка»; canvas NT-08), of the notes and of a PDF: taken and led it moves the sheet
/// at once, by the map's rule (`PolkaGrip`); a touch beside the thumb is the sheet's, which is flicked on there too. It is there while the sheet moves and a little after; at rest there is none, so a hand
/// on the edge of the sheet touches the sheet. VoiceOver scrolls by the map.
struct PolkaScrollStrip: View {
    @ObservedObject var watch: PolkaScrollWatch
    /// The finger on it, down it; nil without one.
    @GestureState private var finger: CGFloat?
    @State private var grip: PolkaGrip?

    var body: some View {
        if let place = watch.place {
            GeometryReader { proxy in
                let track = PolkaMapTrack(length: place.length, across: proxy.size.height, leading: 0, trailing: 0)
                let top = track.x(place.view.lowerBound)
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: PolkaMapMeasure.scrollTrack / 2).fill(PolkaColor.surface3)
                    RoundedRectangle(cornerRadius: PolkaMapMeasure.scrollTrack / 2).fill(PolkaColor.controlBorder)
                        .frame(height: max(track.x(place.view.upperBound) - top, PolkaMapMeasure.scrollTrack))
                        .offset(y: top)
                }
                .frame(width: PolkaMapMeasure.scrollTrack)
                .frame(maxWidth: .infinity)
                .contentShape(PolkaScrollThumb(from: top, to: track.x(place.view.upperBound)))
                .gesture(DragGesture(minimumDistance: 0).updating($finger) { drag, finger, _ in finger = drag.location.y })
                .onChange(of: finger) { was, now in led(place, track, from: was, to: now) }
            }
            .frame(width: PolkaSize.touchMin)
            .padding(.vertical, PolkaMapMeasure.scrollInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            .accessibilityHidden(true)
        }
    }

    /// The finger came down, moved or was lifted. Changes `grip` and scrolls the sheet.
    private func led(_ place: PolkaScrollWatch.Place, _ track: PolkaMapTrack, from was: CGFloat?, to now: CGFloat?) {
        guard let now else {
            grip = nil
            watch.hold(false)
            return
        }
        let at = track.at(now)
        // A grip kept from before is another touch's: the strip may have gone from under the finger.
        guard was != nil, let held = grip else {
            grip = PolkaGrip(at: at, window: place.view, least: track.length(of: PolkaSize.touchMin))
            return watch.hold(true)
        }
        watch.go(to: held.window(at: at, width: place.view.upperBound - place.view.lowerBound, length: place.length).lowerBound)
    }
}

/// Where the strip's thumb is touched: its height, at least a touch target's.
private struct PolkaScrollThumb: Shape {
    let from: CGFloat
    let to: CGFloat

    func path(in rect: CGRect) -> Path {
        let more = max(PolkaSize.touchMin - (to - from), 0) / 2
        return Path(CGRect(x: rect.minX, y: from - more, width: rect.width, height: to - from + 2 * more))
    }
}
