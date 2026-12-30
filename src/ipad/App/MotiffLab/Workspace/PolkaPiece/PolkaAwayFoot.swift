import SwiftUI

/// What stands over the clean paper while the panels are away, in the middle of the screen's foot (canvas BP-05, BP-15), over
/// the notes and over a PDF's pages, which take the whole screen: what is told now (`told`: the notes' or the PDF's notice,
/// BP-08), the first time's words (PolkaPaperHint) and the sign of a take being recorded (PolkaTakeSign), one under another. A touch beside them is the paper's.
struct PolkaAwayFoot<Told: View>: View {
    let text: UIText
    /// The takes of the piece; nil over the PDF of a piece with notes, where nothing is recorded.
    let takes: PolkaTakes?
    @ViewBuilder let told: () -> Told

    var body: some View {
        VStack(spacing: PolkaSpace.sm) {
            Spacer(minLength: 0)
            told()
            PolkaPaperHint(text: text)
            if let takes { PolkaTakeSign(takes: takes, text: text) }
        }
        .frame(maxWidth: .infinity)
        .padding(PolkaSpace.xl)
        // The kit's distance is from the screen's edge, not from the system's bar there.
        .ignoresSafeArea(.container, edges: .bottom)
    }
}
