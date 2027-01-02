import SwiftUI

/// The panel at the foot of a piece's screen, over the map or the shelf (kit rules, «Панель карандаша»; canvas PS-05, PS-11, VP-05): what a tool of the
/// notes needs while it is in hand, the pencil's or the sections'. It lies over the notes, which keep their size and place, and never takes the top
/// bar's; with the other panels away it stands at the sheet's own foot (ST-13). Its surface and its room are here alone; what it holds is its tool's.
struct PolkaFootPanel<Content: View>: View {
    /// The place of the round sign of the pencil before it, at the screen's corner (PolkaFootSigns).
    var sign = false
    /// The left hand writes: the sign stands at the right (ST-19).
    var mirrored = false
    @ViewBuilder let content: Content
    @Environment(\.polkaPanelsAway) private var away

    var body: some View {
        VStack(spacing: PolkaSpace.xs) { content }
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaMeasure.footPanelEnds)
            .frame(maxWidth: .infinity)
            .polkaSurface(.popover)
            .polkaCatches(overNotes: true)
            .padding(mirrored ? .trailing : .leading, sign ? PolkaSize.penBarInset : PolkaSpace.sm)
            .padding(mirrored ? .leading : .trailing, PolkaSpace.sm)
            .padding(.bottom, away ? PolkaMeasure.footPanelAlone : PolkaSpace.sm)
            .accessibilityElement(children: .contain)
    }
}

/// The place of the pencil's round sign and of the steps over it, one under the other (ST-02, ST-19): at the left corner over the map, or at the
/// sheet's foot with the panels away; at the right while the left hand writes (`mirrored`).
struct PolkaFootSigns<Signs: View>: View {
    var mirrored = false
    @ViewBuilder let signs: Signs
    @Environment(\.polkaPanelsAway) private var away

    var body: some View {
        VStack(spacing: PolkaMeasure.footSignEdge) { signs }
            .polkaCatches(overNotes: true)
            .padding(mirrored ? .trailing : .leading, PolkaMeasure.footSignEdge)
            .padding(.bottom, away ? PolkaMeasure.footSignFoot : PolkaMeasure.footSignAbove)
            .frame(maxWidth: .infinity, alignment: mirrored ? .trailing : .leading)
    }
}
