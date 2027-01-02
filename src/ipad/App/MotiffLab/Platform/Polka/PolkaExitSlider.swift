import SwiftUI

/// The way out of sight-reading by a slide (kit rules, «Игра с листа: выход сдвигом», 17.12; canvas D-01…D-03; brief
/// 4.2.11): a track `exit-slider` in size on `paper` in a `control-border` frame, `exit-slider-rest` opaque at rest and
/// without words; its handle, `exit-slider-handle` round on `ledge` with the arrow, slides to the exit's sign at the end.
/// Only a release past `exit-slider-threshold` of the way leaves; short of it, or the touch taken away, the handle
/// springs back, and a tap never leaves. While a finger holds it, it is opaque and a hint under it says what to do
/// (`slide`), past the threshold `release`, with the handle `edge`. VoiceOver and Switch Control leave in one action,
/// the named one or the escape. The kit has no double arrow nor an exit sign: `right` stands for both, on the handle and
/// at the end (Andrei's answer 4 of 18.12: an arrow, not a «×», which asks for a tap that does not leave).
struct PolkaExitSlider: View {
    /// What it does, for VoiceOver («Выйти из игры с листа»), and the hints while held, short of the threshold and past it.
    let name: String
    let slide: String
    let release: String
    let leave: () -> Void
    /// How far the handle has slid, from 0 to 1; nil while no finger holds it. Gesture state, so a touch the iPad takes
    /// away (a call, Control Centre) springs the handle back as a release short of the end does (E-sight-1).
    @GestureState(resetTransaction: Transaction(animation: .easeOut(duration: PolkaMotion.popover)))
    private var slid: Double?

    /// What the pages leave free for it at the top: its way from there and its height.
    static let room = PolkaSize.exitSliderTop + PolkaSize.exitSlider.height

    /// The sign at the track's end, where the handle goes.
    static let endSign = PolkaIconName.right

    /// Between the handle and the track's edge.
    private static let inset = (PolkaSize.exitSlider.height - PolkaSize.exitSliderHandle) / 2
    /// How far the handle's middle travels from its rest to the end.
    static let travel = PolkaSize.exitSlider.width - PolkaSize.exitSliderHandle - inset * 2

    /// The part of the way a drag `across` the track has slid the handle, from 0 to 1.
    static func slid(across: CGFloat) -> Double {
        Double(min(max(across / travel, 0), 1))
    }

    /// Whether a release with the handle `slid` this far leaves: only past the kit's threshold, so a tap (0) or a short
    /// drag springs back (E-sight-1).
    static func leaves(_ slid: Double) -> Bool {
        slid >= PolkaBehavior.exitSliderThreshold
    }

    var body: some View {
        VStack(spacing: PolkaSpace.sm) {
            track
            if let slid {
                Text(Self.leaves(slid) ? release : slide)
                    .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.onLedge)
                    .padding(.horizontal, PolkaSpace.sm).padding(.vertical, PolkaSpace.xs)
                    .background(PolkaColor.ledge, in: RoundedRectangle(cornerRadius: PolkaRadius.xs))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, leave)
        .accessibilityAction(.escape, leave)
    }

    private var track: some View {
        let past = slid.map(Self.leaves) ?? false
        return ZStack(alignment: .leading) {
            Capsule().fill(PolkaColor.paper)
            Capsule().fill(PolkaColor.line)
                .frame(width: PolkaSize.exitSliderHandle + Self.travel * (slid ?? 0))
                .padding(Self.inset)
            PolkaIcon(Self.endSign, size: PolkaMeasure.iconLarge)
                .foregroundStyle(slid == nil ? PolkaColor.textMuted : PolkaColor.ink)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, PolkaSpace.md)
            PolkaIcon(.right, size: PolkaMeasure.iconSmall)
                .foregroundStyle(past ? PolkaColor.ink : PolkaColor.onLedge)
                .frame(width: PolkaSize.exitSliderHandle, height: PolkaSize.exitSliderHandle)
                .background(past ? PolkaColor.on : PolkaColor.ledge, in: Circle())
                .offset(x: Self.inset + Self.travel * (slid ?? 0))
        }
        .frame(width: PolkaSize.exitSlider.width, height: PolkaSize.exitSlider.height)
        .overlay { Capsule().strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaSize.lineWidth) }
        .opacity(slid == nil ? PolkaOpacity.exitSliderRest : 1)
        .contentShape(Capsule())
        .gesture(DragGesture(minimumDistance: 0)
            .updating($slid) { drag, slid, _ in slid = Self.slid(across: drag.translation.width) }
            .onEnded { drag in if Self.leaves(Self.slid(across: drag.translation.width)) { leave() } })
    }
}
