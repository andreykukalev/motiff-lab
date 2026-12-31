import SwiftUI

/// What things lie on over the screen: the one table of their tones, corners, shadows and edges. A new window, menu or panel takes
/// its surface from here by what it is, and never draws one: another tone for a kind of surface is changed here, for all of
/// them at once (Andrei, 31 December: one look in every window). `tests/shared/polka-kit.test.mjs` holds the screens to it.
struct PolkaSurface: Sendable {
    let tone: Color
    var corner: CGFloat = 0
    var shadow: PolkaShadowToken?
    var edge: Edge?
    /// Its controls are drawn in the tones of a window (PolkaWindowTones.swift), not outlined as beside the notes.
    var windowTones = false

    /// The line round it.
    struct Edge: Sendable {
        let colour: Color
        let width: CGFloat
    }

    /// A window and the settings, over the `scrim` (`PolkaDialogCard`).
    static let window = PolkaSurface(tone: PolkaColor.window, corner: PolkaRadius.xxl, shadow: PolkaShadow.dialog, windowTones: true)
    /// A panel at the side of the notes or in a window over them (`PolkaPanel`); its one edge is the panel's.
    static let panel = PolkaSurface(tone: PolkaColor.ground)
    /// A menu or a small window at the control that opened it (`polkaPopover`), and what stands over the notes as one.
    static let popover = PolkaSurface(tone: PolkaColor.paper, corner: PolkaRadius.xl, shadow: PolkaShadow.popover,
                                      edge: Edge(colour: PolkaColor.line, width: PolkaSize.lineWidth))
    /// A list opened from its field, over a popover or a window (`PolkaListButton`).
    static let list = PolkaSurface(tone: PolkaColor.paper, corner: PolkaRadius.md, shadow: PolkaShadow.popover,
                                   edge: Edge(colour: PolkaColor.controlBorder, width: PolkaMeasure.controlBorderWidth))

    var shape: RoundedRectangle { RoundedRectangle(cornerRadius: corner) }
}

extension View {
    /// Lies on `surface`, in its own shape.
    func polkaSurface(_ surface: PolkaSurface) -> some View {
        polkaSurface(surface, in: surface.shape)
    }

    /// Lies on `surface` in another shape (a capsule).
    func polkaSurface(_ surface: PolkaSurface, in shape: some InsettableShape) -> some View {
        transformEnvironment(\.polkaWindowTones) { if surface.windowTones { $0 = true } }
            // The shadow is the plate's alone: laid on the whole view, every control in it would cast one too.
            .background {
                if let shadow = surface.shadow { shape.fill(surface.tone).polkaShadow(shadow) } else { shape.fill(surface.tone) }
            }
            .overlay {
                if let edge = surface.edge { shape.strokeBorder(edge.colour, lineWidth: edge.width).allowsHitTesting(false) }
            }
    }
}
