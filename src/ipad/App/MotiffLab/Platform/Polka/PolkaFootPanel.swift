import SwiftUI

/// The panel at the foot of a piece's screen, over the map or the shelf (kit rules, «Панель карандаша»; canvas PS-05, PS-11, VP-05): what a tool of the
/// notes needs while it is in hand, the pencil's or the sections'. It lies over the notes, which keep their size and place, and never takes the top
/// bar's. Its surface and its room are here alone; what it holds is its tool's.
struct PolkaFootPanel<Content: View>: View {
    /// The place of the round sign of the pencil before it, at the screen's corner.
    var sign = false
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: PolkaSpace.xs) { content }
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaMeasure.footPanelEnds)
            .frame(maxWidth: .infinity)
            .polkaSurface(.popover)
            .polkaCatches(overNotes: true)
            .padding(.leading, sign ? PolkaSize.penBarInset : PolkaSpace.sm)
            .padding(.trailing, PolkaSpace.sm)
            .padding(.bottom, PolkaSpace.sm)
            .accessibilityElement(children: .contain)
    }
}
