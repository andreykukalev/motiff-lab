import SwiftUI

/// What things lie on over the screen: the one table of their tones, corners, shadows and edges. A new window, menu or panel takes
/// its surface from here by what it is, and never draws one: another tone for a kind of surface is changed here, for all of
/// them at once (Andrei, 31 December: one look in every window). `tests/shared/polka-kit.test.mjs` holds the screens to it.
struct PolkaSurface: Sendable {
    var tone: Color
    var corner: CGFloat = 0
    var shadow: PolkaShadowToken?
    var edge: Edge?

    /// The line round it.
    struct Edge: Sendable {
        let colour: Color
        let width: CGFloat
    }

    /// A window and the settings, over the `scrim` (`PolkaDialogCard`).
    static let window = PolkaSurface(tone: PolkaColor.paper, corner: PolkaRadius.xxl, shadow: PolkaShadow.dialog)
    /// A panel at the side of the notes or in a window over them (`PolkaPanel`): no corner and no shadow, a `line` at its left.
    static let panel = PolkaSurface(tone: PolkaColor.paper)
    /// A menu, a list or a small window at the control that opened it (`polkaPopover`, `PolkaListButton`), and what stands over the notes as one.
    static let popover = PolkaSurface(tone: PolkaColor.paper, corner: PolkaRadius.xl, shadow: PolkaShadow.popover,
                                      edge: Edge(colour: PolkaColor.line, width: PolkaSize.lineWidth))

    /// The menu of a menu's own heading, over it (`polkaMenuCard`; canvas SP-02).
    static let card = PolkaSurface(tone: PolkaColor.raised, corner: PolkaRadius.md, shadow: PolkaShadow.popover,
                                   edge: Edge(colour: PolkaColor.line, width: PolkaSize.lineWidth))

    /// The white capsule at the sheet's foot while the panels are away (`PolkaSheetBeats`; canvas NE-11, BP-09): on no band, so the sheet's own white.
    static let capsule = PolkaSurface(tone: PolkaColor.raised, corner: PolkaRadius.md, shadow: PolkaShadow.popover)

    /// The round sign of the pencil while it is on, and a step over it (`PolkaFootSign`, `PolkaFootStep`; canvas ST-02), each in a circle.
    static let sign = PolkaSurface(tone: PolkaColor.on, shadow: PolkaShadow.popover)
    static let step = PolkaSurface(tone: PolkaColor.paper, shadow: PolkaShadow.popover)

    var shape: RoundedRectangle { RoundedRectangle(cornerRadius: corner) }

    /// The same surface in another tone: a control's own, under the finger.
    func toned(_ tone: Color) -> PolkaSurface {
        var surface = self
        surface.tone = tone
        return surface
    }
}

extension View {
    /// Lies on `surface`, in its own shape.
    func polkaSurface(_ surface: PolkaSurface) -> some View {
        polkaSurface(surface, in: surface.shape)
    }

    /// Lies on `surface` in another shape (a capsule).
    func polkaSurface(_ surface: PolkaSurface, in shape: some InsettableShape) -> some View {
        // The shadow is the plate's alone: laid on the whole view, every control in it would cast one too.
        background {
            if let shadow = surface.shadow { shape.fill(surface.tone).polkaShadow(shadow) } else { shape.fill(surface.tone) }
        }
        .overlay {
            if let edge = surface.edge { shape.strokeBorder(edge.colour, lineWidth: edge.width).allowsHitTesting(false) }
        }
    }
}
