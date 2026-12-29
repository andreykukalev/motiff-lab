import SwiftUI

/// The handle at the foot of an edge, the recording's ring (PolkaWaveRing; kit rules, «Курсор звука, место и что
/// звучит»: «кольцо 18 … в зоне 44»), its centre on the tint's foot, in a touch target 44 wide from the tint's top to
/// the ring's target's foot: a drag hands over where the edge would stand, counted from where it stood as the drag
/// began. The handle of the stretch of a video's sound (PolkaVideoSoundHandle), which has a drag of its own; the
/// recording's rings are taken by the wave's one gesture (PolkaRecordingTouches).
struct PolkaEdgeKnob: View {
    /// How far the target reaches below the tint: half the ring's target, so the ring's centre is on the tint's foot.
    static let below = PolkaSize.touchMin / 2

    let height: CGFloat
    /// Where the edge stands, in milliseconds.
    let moment: Int
    /// The milliseconds a drag of that many points is.
    let stretch: (Double) -> Int
    let move: (Int) -> Void
    @State private var dragFrom: Int?

    var body: some View {
        let drag = DragGesture(minimumDistance: PolkaMeasure.dragStart)
            .onChanged { drag in
                let from = dragFrom ?? moment
                dragFrom = from
                move(from + stretch(drag.translation.width))
            }
            .onEnded { _ in dragFrom = nil }
        PolkaWaveRing()
            .frame(width: PolkaSize.touchMin, height: height + Self.below, alignment: .bottom)
            .contentShape(Rectangle())
            .gesture(drag)
            .polkaListTouch(nil)
    }
}
