import SwiftUI

/// What stands over the sheet while the panels are away, in the middle of the screen's foot (canvas BP-05, BP-15), over
/// the notes and over a PDF's pages, which take the whole screen: what is told now (`told`: the notes' or the PDF's notice,
/// BP-08, on a band of the page from side to side), over it the first time's words (PolkaPaperHint), and under it the beats of a count or of the metronome (PolkaSheetBeats). A touch beside them is the paper's.
struct PolkaAwayFoot<Told: View>: View {
    let text: UIText
    /// Observed for the pencil's panel, which stands alone at the foot: all this stands over it then.
    @ObservedObject var pencil: PencilPanel
    let counting: PolkaCounting
    @ViewBuilder let told: () -> Told

    /// How far a message stands over the screen's edge.
    private static var foot: CGFloat { PolkaMessageMeasure.foot - PolkaSize.messageLine }

    var body: some View {
        VStack(spacing: PolkaSpace.sm) {
            Spacer(minLength: 0)
            // Over the message, whose place it leaves alone while it shows nothing.
            PolkaPaperHint(text: text)
            told().frame(minHeight: PolkaSize.messageLine)
            PolkaSheetBeats(counting).padding(.horizontal, PolkaSpace.xl).padding(.bottom, PolkaCountMeasure.sheetFoot - Self.foot)
        }
        .frame(maxWidth: .infinity)
        .environment(\.polkaMessageOverNotes, true)
        .padding(.bottom, pencil.shows ? pencil.height + PolkaSpace.sm : Self.foot)
        // The kit's distance is from the screen's edge, not from the system's bar there.
        .ignoresSafeArea(.container, edges: pencil.shows ? [] : .bottom)
    }
}
