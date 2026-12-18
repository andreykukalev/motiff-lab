import SwiftUI

/// A brass knob at the foot of an edge (kit rules, «Выбранное место»), in a touch target 44 wide as tall as the tint:
/// a drag hands over where the edge would stand, counted from where it stood as the drag began. The knob of the stretch
/// of a video's sound (PolkaVideoSoundHandle); the recording's segment has rings the wave's one gesture takes
/// (PolkaWaveRing, PolkaRecordingTouches).
struct PolkaEdgeKnob: View {
    let height: CGFloat
    /// Where the edge stands, in milliseconds.
    let moment: Int
    /// The milliseconds a drag of that many points is.
    let stretch: (Double) -> Int
    let move: (Int) -> Void
    @State private var dragFrom: Int?

    var body: some View {
        let drag = DragGesture()
            .onChanged { drag in
                let from = dragFrom ?? moment
                dragFrom = from
                move(from + stretch(drag.translation.width))
            }
            .onEnded { _ in dragFrom = nil }
        Circle().fill(PolkaColor.brass)
            .overlay { Circle().strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeKnobBorder) }
            .frame(width: PolkaMeasure.placeKnob, height: PolkaMeasure.placeKnob)
            .frame(width: PolkaSize.touchMin, height: height + PolkaMeasure.placeKnob, alignment: .bottom)
            .contentShape(Rectangle())
            .gesture(drag)
    }
}
