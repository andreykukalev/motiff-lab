import SwiftUI

/// The strip at the sheet's right edge (kit rules, «Прокрутка»; canvas NT-08), of the notes and of a PDF: taken and led it moves the sheet
/// at once, by the map's rule (`PolkaGrip`). It is there while the sheet moves and a little after; at rest there is none, so a hand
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
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).updating($finger) { drag, finger, _ in finger = drag.location.y })
                .onChange(of: finger) { _, now in led(place, track, to: now) }
            }
            .frame(width: PolkaSize.touchMin)
            .padding(.vertical, PolkaMapMeasure.scrollInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            .accessibilityHidden(true)
        }
    }

    /// The finger came down, moved or was lifted. Changes `grip` and scrolls the sheet.
    private func led(_ place: PolkaScrollWatch.Place, _ track: PolkaMapTrack, to now: CGFloat?) {
        guard let now else {
            grip = nil
            watch.hold(false)
            return
        }
        let at = track.at(now)
        let first = grip == nil
        let held = grip ?? PolkaGrip(at: at, window: place.view, least: track.length(of: PolkaSize.touchMin))
        if first {
            grip = held
            watch.hold(true)
        }
        if !first || !held.inside {
            watch.go(to: held.window(at: at, width: place.view.upperBound - place.view.lowerBound, length: place.length).lowerBound)
        }
    }
}
