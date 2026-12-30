import SwiftUI

/// What stands over the clean paper while the panels are away, in the middle of the screen's foot (canvas BP-05, BP-15), over
/// the notes and over a PDF's pages, which take the whole screen: what is told now (`told`: the notes' or the PDF's notice,
/// BP-08), the first time's words (PolkaPaperHint) and the sign of a take being recorded (PolkaTakeSign), one under another. A touch beside them is the paper's.
struct PolkaAwayFoot<Told: View>: View {
    let text: UIText
    /// The takes of the piece; nil over the PDF of a piece with notes, where nothing is recorded.
    let takes: PolkaTakes?
    @ViewBuilder let told: () -> Told

    /// How far a message stands over the screen's edge.
    private static var foot: CGFloat { PolkaMessageMeasure.foot - PolkaSize.messageLine }

    var body: some View {
        VStack(spacing: PolkaSpace.sm) {
            Spacer(minLength: 0)
            // Over the message, whose place it leaves alone while it shows nothing.
            PolkaPaperHint(text: text)
            told().frame(minHeight: PolkaSize.messageLine)
            if let takes { PolkaTakeSign(takes: takes, text: text).padding(.bottom, PolkaSpace.xl - Self.foot) }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, PolkaSpace.xl)
        .padding(.bottom, Self.foot)
        // The kit's distance is from the screen's edge, not from the system's bar there.
        .ignoresSafeArea(.container, edges: .bottom)
    }
}
