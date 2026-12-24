import SwiftUI

/// What stands over the clean paper while the panels are away, in the middle of the screen's foot (canvas BP-05, BP-15), over
/// the notes and over a PDF's pages, which take the whole screen: the first time's line (PolkaPaperHint) and the sign of a
/// take being recorded (PolkaTakeSign), one under the other. A touch beside them is the paper's.
struct PolkaAwayFoot: View {
    let text: UIText
    /// The takes of the piece; nil where nothing is recorded, a piece that is only a PDF.
    let takes: PolkaTakes?

    var body: some View {
        VStack(spacing: PolkaSpace.sm) {
            Spacer(minLength: 0)
            PolkaPaperHint(text: text)
            if let takes { PolkaTakeSign(takes: takes, text: text) }
        }
        .frame(maxWidth: .infinity)
        .padding(PolkaSpace.xl)
        // The kit's distance is from the screen's edge, not from the system's bar there.
        .ignoresSafeArea(.container, edges: .bottom)
    }
}
